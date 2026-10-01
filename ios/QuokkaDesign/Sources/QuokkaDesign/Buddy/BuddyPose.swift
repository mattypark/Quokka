import SwiftUI

/// What the Quokka is doing with its phone.
///
/// Four content-making poses, Matthew's brief (2026-10-01): "content creating, like a phone".
/// The free hand rests on the hip in every one of them, so a dance move that swings that arm
/// starts from the same place whatever the pose, and the phone arm is what tells them apart.
public enum BuddyPose: String, CaseIterable, Sendable {
    /// Phone up at arm's length, its back and lens toward you.
    case filming
    /// Phone held out and turned back at its own face.
    case selfie
    /// Phone at its side, screen out, the lines scrolling under its thumb.
    case scrolling
    /// Phone held low, eyes down on it.
    case reading

    public var rig: BuddyRig {
        var rig = BuddyRig.restingHandOnHip
        switch self {
        case .filming:
            rig.phoneShoulder = 155
            rig.phoneElbow = 15
            rig.lookX = 0.35
            rig.lookY = -0.7
        case .selfie:
            rig.phoneShoulder = 125
            rig.phoneElbow = 15
            rig.phoneTilt = -60
            rig.phoneTurn = 0.1
            rig.tilt = 6
            rig.lookX = 0.8
            rig.lookY = -0.5
        case .scrolling:
            rig.phoneShoulder = 25
            rig.phoneElbow = 120
            rig.phoneTilt = -43
            rig.phoneTurn = 1
            rig.lookX = 0.9
            rig.lookY = 0.1
        case .reading:
            rig.phoneShoulder = 12
            rig.phoneElbow = 88
            rig.phoneTilt = -110
            rig.phoneTurn = 1
            rig.lookX = 0.8
            rig.lookY = 1
        }
        return rig
    }

    /// One sentence for VoiceOver, so the figure says what it is doing rather than "image".
    public var accessibilityLabel: String {
        switch self {
        case .filming: "Quokka, filming on its phone"
        case .selfie: "Quokka, taking a selfie"
        case .scrolling: "Quokka, scrolling on its phone"
        case .reading: "Quokka, reading its phone"
        }
    }
}

extension BuddyRig {
    /// Hand on the hip, feet a little apart: the stance every pose starts from.
    static var restingHandOnHip: BuddyRig {
        var rig = BuddyRig()
        rig.freeShoulder = 42
        rig.freeElbow = -88
        rig.freeHip = 9
        rig.phoneHip = 9
        return rig
    }
}
