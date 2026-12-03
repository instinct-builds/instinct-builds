import Foundation

/// Standard miniature gaming scales (output height of the figure, mm).
public let fkStandardScalesMM: [Float] = [28, 32, 54, 75]

/// Scale factor that brings a figure of `currentHeightMM` to `targetHeightMM`.
public func fkScaleFactor(currentHeightMM: Float, targetHeightMM: Float) -> Float {
    guard currentHeightMM > 0 else { return 1 }
    return targetHeightMM / currentHeightMM
}
