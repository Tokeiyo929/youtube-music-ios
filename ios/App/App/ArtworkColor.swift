struct ArtworkColor: Equatable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8

    /// Weight saturated pixels more heavily than gray letterboxing.
    static func sample(_ pixels: [UInt8]) -> Self? {
        guard pixels.count >= 4 else { return nil }
        var sumR = 0.0, sumG = 0.0, sumB = 0.0, sumWeight = 0.0
        for offset in stride(from: 0, to: pixels.count - 3, by: 4) {
            let r = Double(pixels[offset])
            let g = Double(pixels[offset + 1])
            let b = Double(pixels[offset + 2])
            let weight = max(max(r, g, b) - min(r, g, b), 1)
            sumR += r * weight
            sumG += g * weight
            sumB += b * weight
            sumWeight += weight
        }
        return Self(red: UInt8((sumR / sumWeight).rounded()),
                    green: UInt8((sumG / sumWeight).rounded()),
                    blue: UInt8((sumB / sumWeight).rounded()))
    }
}
