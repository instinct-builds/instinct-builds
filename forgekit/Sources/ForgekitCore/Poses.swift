import Foundation
import simd

/// A pose is a set of joint angles in degrees. Conventions (same for both
/// sides): shoulder.x raises the arm forward, shoulder.z swings it outward;
/// elbow bends forward; thigh.x raises the leg forward, thigh.z swings it
/// outward; knee bends backward.
public struct FKPose {
    public var name: String
    public var hipsYaw: Float = 0
    public var hipsRoll: Float = 0
    public var chestPitch: Float = 0
    public var chestYaw: Float = 0
    public var chestRoll: Float = 0
    public var headPitch: Float = 0
    public var headYaw: Float = 0
    public var headRoll: Float = 0
    public var shoulderL: SIMD2<Float> = .zero
    public var shoulderR: SIMD2<Float> = .zero
    public var elbowL: Float = 0
    public var elbowR: Float = 0
    public var thighL: SIMD2<Float> = .zero
    public var thighR: SIMD2<Float> = .zero
    public var kneeL: Float = 0
    public var kneeR: Float = 0
    /// Extra height above the base for jumps (design units).
    public var lift: Float = 0
}

private func P(_ name: String, _ f: (inout FKPose) -> Void) -> FKPose {
    var p = FKPose(name: name)
    f(&p)
    return p
}

public let fkPoseCatalog: [FKPose] = [
    P("idle") { _ in },
    P("attention") { p in p.shoulderL = [0, -8]; p.shoulderR = [0, -8]; p.chestPitch = -3 },
    P("relaxed") { p in p.hipsRoll = 4; p.chestRoll = -4; p.thighR = [0, 6]; p.headYaw = 8; p.shoulderL = [4, 4]; p.shoulderR = [-4, 2] },
    P("hands on hips") { p in p.shoulderL = [0, 40]; p.shoulderR = [0, 40]; p.elbowL = 80; p.elbowR = 80; p.thighL = [0, 6]; p.thighR = [0, 6] },
    P("arms crossed") { p in p.shoulderL = [30, -15]; p.shoulderR = [30, -15]; p.elbowL = 120; p.elbowR = 120; p.headPitch = 4 },
    P("wave right") { p in p.shoulderR = [20, 110]; p.elbowR = 70; p.headYaw = -10 },
    P("wave left") { p in p.shoulderL = [20, 110]; p.elbowL = 70; p.headYaw = 10 },
    P("salute") { p in p.shoulderR = [20, 80]; p.elbowR = 130; p.shoulderL = [0, -8]; p.chestPitch = -4 },
    P("point forward") { p in p.shoulderR = [90, 4]; p.elbowR = 0; p.chestYaw = 10; p.headYaw = 10 },
    P("point up") { p in p.shoulderR = [0, 160]; p.chestRoll = 3; p.headPitch = -8 },
    P("victory") { p in p.shoulderL = [10, 150]; p.shoulderR = [10, 150]; p.elbowL = 20; p.elbowR = 20; p.headPitch = -12 },
    P("cheer") { p in p.shoulderL = [0, 165]; p.shoulderR = [0, 130]; p.elbowR = 40; p.headPitch = -15; p.thighL = [0, 10]; p.thighR = [0, 10] },
    P("sword ready") { p in p.shoulderR = [75, 10]; p.elbowR = 70; p.shoulderL = [20, 30]; p.elbowL = 80; p.thighL = [18, 8]; p.thighR = [-10, 8]; p.kneeL = 25; p.kneeR = 15; p.chestYaw = 12 },
    P("overhead strike") { p in p.shoulderR = [160, 8]; p.elbowR = 50; p.shoulderL = [40, 20]; p.elbowL = 40; p.chestPitch = -10; p.thighL = [22, 6]; p.kneeL = 20; p.thighR = [-14, 6] },
    P("slash") { p in p.shoulderR = [100, 60]; p.elbowR = 10; p.chestYaw = -35; p.hipsYaw = -15; p.thighL = [20, 10]; p.kneeL = 30; p.thighR = [-18, 10]; p.kneeR = 10; p.shoulderL = [10, 60] },
    P("thrust") { p in p.shoulderR = [80, 0]; p.elbowR = 5; p.chestPitch = 10; p.thighL = [32, 4]; p.kneeL = 40; p.thighR = [-24, 4]; p.kneeR = 5; p.shoulderL = [0, 50]; p.headPitch = -8 },
    P("defend") { p in p.shoulderL = [70, 0]; p.elbowL = 100; p.shoulderR = [55, 10]; p.elbowR = 70; p.thighL = [14, 6]; p.thighR = [-10, 6]; p.kneeL = 30; p.kneeR = 20; p.chestPitch = 8 },
    P("block high") { p in p.shoulderL = [130, 10]; p.elbowL = 110; p.shoulderR = [130, 10]; p.elbowR = 110; p.headPitch = 6; p.thighL = [8, 6]; p.thighR = [8, 6]; p.kneeL = 14; p.kneeR = 14 },
    P("bow draw") { p in p.shoulderL = [90, 0]; p.shoulderR = [85, 0]; p.elbowR = 130; p.chestYaw = 55; p.headYaw = -55; p.thighL = [0, 14]; p.thighR = [0, 14] },
    P("cast forward") { p in p.shoulderL = [80, 10]; p.shoulderR = [80, 10]; p.elbowL = 20; p.elbowR = 20; p.chestPitch = -5; p.thighL = [10, 6]; p.thighR = [-6, 6] },
    P("cast overhead") { p in p.shoulderL = [150, 20]; p.shoulderR = [150, 20]; p.elbowL = 20; p.elbowR = 20; p.headPitch = -18; p.chestPitch = -8 },
    P("cast sideways") { p in p.shoulderR = [20, 90]; p.shoulderL = [20, 20]; p.elbowL = 80; p.chestYaw = -20; p.headYaw = 25 },
    P("walk 1") { p in p.thighL = [28, 0]; p.kneeL = 8; p.thighR = [-24, 0]; p.kneeR = 28; p.shoulderL = [-26, 0]; p.shoulderR = [26, 0]; p.elbowL = 10; p.elbowR = 30; p.hipsYaw = 6; p.chestYaw = -6 },
    P("walk 2") { p in p.thighR = [28, 0]; p.kneeR = 8; p.thighL = [-24, 0]; p.kneeL = 28; p.shoulderR = [-26, 0]; p.shoulderL = [26, 0]; p.elbowR = 10; p.elbowL = 30; p.hipsYaw = -6; p.chestYaw = 6 },
    P("stride") { p in p.thighL = [40, 0]; p.kneeL = 10; p.thighR = [-30, 0]; p.kneeR = 30; p.shoulderL = [-35, 0]; p.shoulderR = [35, 0]; p.elbowR = 50; p.elbowL = 20; p.chestPitch = 6 },
    P("run") { p in p.thighL = [70, 0]; p.kneeL = 60; p.thighR = [-35, 0]; p.kneeR = 70; p.shoulderL = [-55, 0]; p.shoulderR = [55, 0]; p.elbowL = 90; p.elbowR = 90; p.chestPitch = 14; p.lift = 1.2 },
    P("sprint") { p in p.thighL = [85, 0]; p.kneeL = 85; p.thighR = [-45, 0]; p.kneeR = 90; p.shoulderL = [-70, 0]; p.shoulderR = [70, 0]; p.elbowL = 100; p.elbowR = 100; p.chestPitch = 24; p.headPitch = -14; p.lift = 2.0 },
    P("crouch") { p in p.thighL = [70, 18]; p.thighR = [70, 18]; p.kneeL = 120; p.kneeR = 120; p.chestPitch = 25; p.shoulderL = [40, 10]; p.shoulderR = [40, 10]; p.elbowL = 40; p.elbowR = 40; p.headPitch = -20 },
    P("kneel right") { p in p.thighL = [85, 5]; p.kneeL = 85; p.thighR = [-5, 8]; p.kneeR = 130; p.chestPitch = 8; p.shoulderL = [30, 0]; p.shoulderR = [20, 10]; p.elbowL = 40 },
    P("kneel left") { p in p.thighR = [85, 5]; p.kneeR = 85; p.thighL = [-5, 8]; p.kneeL = 130; p.chestPitch = 8; p.shoulderR = [30, 0]; p.shoulderL = [20, 10]; p.elbowR = 40 },
    P("sneak") { p in p.thighL = [40, 6]; p.kneeL = 60; p.thighR = [-10, 6]; p.kneeR = 70; p.chestPitch = 30; p.headPitch = -28; p.shoulderL = [20, 20]; p.shoulderR = [50, 10]; p.elbowR = 80 },
    P("sit") { p in p.thighL = [90, 6]; p.thighR = [90, 6]; p.kneeL = 90; p.kneeR = 90; p.shoulderL = [30, 4]; p.shoulderR = [30, 4]; p.elbowL = 60; p.elbowR = 60 },
    P("jump") { p in p.thighL = [20, 12]; p.thighR = [20, 12]; p.kneeL = 50; p.kneeR = 50; p.shoulderL = [20, 100]; p.shoulderR = [20, 100]; p.lift = 5 },
    P("leap attack") { p in p.thighL = [60, 8]; p.kneeL = 50; p.thighR = [-30, 8]; p.kneeR = 90; p.shoulderR = [150, 10]; p.elbowR = 30; p.shoulderL = [30, 40]; p.chestPitch = 14; p.lift = 6 },
    P("dodge back") { p in p.chestPitch = -18; p.headPitch = 8; p.thighL = [-20, 8]; p.thighR = [22, 8]; p.kneeL = 10; p.kneeR = 40; p.shoulderL = [30, 40]; p.shoulderR = [40, 50]; p.elbowR = 60; p.lift = 1.0 },
    P("stagger") { p in p.chestPitch = -12; p.chestRoll = 12; p.headRoll = 10; p.shoulderL = [-20, 70]; p.shoulderR = [40, 40]; p.elbowR = 50; p.thighL = [14, 14]; p.thighR = [-14, 10]; p.kneeR = 20 },
    P("victory fist") { p in p.shoulderR = [30, 125]; p.elbowR = 90; p.headPitch = -14; p.chestPitch = -6; p.shoulderL = [0, 12] },
    P("praying") { p in p.shoulderL = [50, 6]; p.shoulderR = [50, 6]; p.elbowL = 110; p.elbowR = 110; p.headPitch = 22; p.chestPitch = 6 },
    P("thinking") { p in p.shoulderR = [60, 6]; p.elbowR = 140; p.shoulderL = [30, 6]; p.elbowL = 100; p.headPitch = 8; p.headRoll = 8; p.headYaw = -10 },
    P("look left") { p in p.headYaw = 40; p.chestYaw = 12; p.shoulderL = [0, 10] },
    P("look right") { p in p.headYaw = -40; p.chestYaw = -12; p.shoulderR = [0, 10] },
    P("hunch") { p in p.chestPitch = 28; p.headPitch = -22; p.shoulderL = [20, 4]; p.shoulderR = [20, 4]; p.elbowL = 30; p.elbowR = 30 },
    P("flex") { p in p.shoulderL = [10, 90]; p.shoulderR = [10, 90]; p.elbowL = 130; p.elbowR = 130; p.thighL = [0, 14]; p.thighR = [0, 14]; p.headPitch = -6 },
]

public func fkPose(named name: String) -> FKPose {
    fkPoseCatalog.first { $0.name == name } ?? fkPoseCatalog[0]
}
