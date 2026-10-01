import Foundation
import GRDB
import QuokkaEngine

/// The Mind's memory: the bets it made and the events that settle them (`docs/MIND.md` §5).
///
/// On the phone only. It reaches the `quokka-mcp` mirror behind "Let Claude read your library"
/// and nowhere else.
extension QuokkaStore {

    // MARK: - Bets

    /// Every bet, newest first.
    func mindBets() throws -> [Bet] {
        try dbPool.read { db in
            try String.fetchAll(db, sql: "SELECT body FROM mind_bet ORDER BY madeAt DESC")
                // A row this build cannot read is skipped, not fatal: a newer build may have
                // written a bet shape this one does not know.
                .compactMap { try? JSONDecoder().decode(Bet.self, from: Data($0.utf8)) }
        }
    }

    /// Writes bets, replacing any with the same id.
    func saveBets(_ bets: [Bet]) throws {
        guard !bets.isEmpty else { return }
        let encoder = JSONEncoder()
        let rows = try bets.map { (bet: $0, body: String(decoding: try encoder.encode($0), as: UTF8.self)) }
        try dbPool.write { db in
            for row in rows {
                try db.execute(
                    sql: """
                        INSERT INTO mind_bet (id, body, status, madeAt) VALUES (?, ?, ?, ?)
                        ON CONFLICT(id) DO UPDATE SET body = excluded.body, status = excluded.status
                        """,
                    arguments: [row.bet.id.uuidString, row.body, row.bet.status.rawValue, row.bet.madeAt])
            }
        }
    }

    /// Writes bets that are not stored yet and leaves existing ones alone -- so the fixed-id
    /// first bet is made once, and a withdrawn one is not reopened by being proposed again.
    func insertBetsIfAbsent(_ bets: [Bet]) throws {
        guard !bets.isEmpty else { return }
        let encoder = JSONEncoder()
        let rows = try bets.map { (bet: $0, body: String(decoding: try encoder.encode($0), as: UTF8.self)) }
        try dbPool.write { db in
            for row in rows {
                try db.execute(
                    sql: "INSERT OR IGNORE INTO mind_bet (id, body, status, madeAt) VALUES (?, ?, ?, ?)",
                    arguments: [row.bet.id.uuidString, row.body, row.bet.status.rawValue, row.bet.madeAt])
            }
        }
    }

    // MARK: - Events

    func recordMindEvent(_ event: MindEvent) throws {
        try dbPool.write { db in
            try db.execute(
                sql: "INSERT INTO mind_event (kind, at, itemID, subject) VALUES (?, ?, ?, ?)",
                arguments: [event.kind.rawValue, event.at, event.itemID, event.subject])
        }
    }

    /// Events at or after `since`, oldest first. Kinds this build does not know are skipped.
    func mindEvents(since: Date) throws -> [MindEvent] {
        try dbPool.read { db in
            try Row.fetchAll(
                db,
                sql: "SELECT kind, at, itemID, subject FROM mind_event WHERE at >= ? ORDER BY at ASC",
                arguments: [since]
            ).compactMap { row in
                guard let kind = MindEvent.Kind(rawValue: row["kind"]) else { return nil }
                return MindEvent(kind: kind, at: row["at"], itemID: row["itemID"], subject: row["subject"])
            }
        }
    }

    /// Every read or bet the person has said is not them.
    func mindWithdrawals() throws -> Set<String> {
        try dbPool.read { db in
            Set(try String.fetchAll(
                db,
                sql: "SELECT subject FROM mind_event WHERE kind = ? AND subject IS NOT NULL",
                arguments: [MindEvent.Kind.notMe.rawValue]))
        }
    }

    /// The items behind the newest single saves, newest first: what save-pattern bets count.
    func recentlySavedItems(limit: Int) throws -> [Item] {
        try dbPool.read { db in
            try Item.fetchAll(
                db,
                sql: """
                    SELECT i.* FROM mind_event e JOIN item i ON i.id = e.itemID
                    WHERE e.kind = ?
                    GROUP BY i.id
                    ORDER BY MAX(e.at) DESC
                    LIMIT ?
                    """,
                arguments: [MindEvent.Kind.saved.rawValue, limit])
        }
    }
}
