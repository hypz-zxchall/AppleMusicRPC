import SwiftUI

public struct EqualizerBarsView: View {
    public var isPlaying: Bool
    public var color: Color

    public init(
        isPlaying: Bool,
        color: Color = Color(red: 0.98, green: 0.14, blue: 0.24)
    ) {
        self.isPlaying = isPlaying
        self.color = color
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 0.08, paused: !isPlaying)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .bottom, spacing: 2.2) {
                ForEach(0..<3, id: \.self) { index in
                    let height = barHeight(for: index, time: t)
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(color)
                        .frame(width: 2.8, height: height)
                }
            }
            .frame(width: 14, height: 14, alignment: .bottom)
        }
    }

    private func barHeight(for index: Int, time: TimeInterval) -> CGFloat {
        guard isPlaying else {
            return [4.0, 7.0, 5.0][index]
        }
        let speeds = [7.2, 9.4, 6.1]
        let phases = [0.0, 1.9, 3.4]
        let wave = (sin(time * speeds[index] + phases[index]) + 1.0) * 0.5
        return 3.5 + CGFloat(wave) * 10.5
    }
}
