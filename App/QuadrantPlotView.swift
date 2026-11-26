import AppKit
import CandraCore
import SwiftUI

/// The Radical Candor 2×2: the four quadrants with the overall one at full strength, and a numbered
/// dot per moment. Hovering a dot shows its time and quote; clicking it picks its moment.
struct QuadrantPlotView: View {
    let plot: QuadrantPlot
    /// Picks a moment, as clicking it in the list does.
    let pick: (Int) -> Void
    @State private var hovered: Int?

    private let side: CGFloat = 210
    private var dotSide: CGFloat { side * QuadrantPlot.dotSize }

    var body: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow {
                AxisTitle(text: "Care Personally")
                    .fixedSize()
                    .rotationEffect(.degrees(-90))
                    .frame(width: 14, height: side)
                area
            }
            GridRow {
                Color.clear.frame(width: 14, height: 14)
                AxisTitle(text: "Challenge Directly").frame(width: side, height: 14)
            }
        }
        .fixedSize()
    }

    private var area: some View {
        ZStack(alignment: .topLeading) {
            quadrants
            ForEach(plot.dots, id: \.number) { dot in
                DotView(dot: dot, side: dotSide, isHovered: hovered == dot.number) { pick(dot.selection) }
                    .onHover { hovering in
                        if hovering {
                            hovered = dot.number
                        } else if hovered == dot.number {
                            hovered = nil
                        }
                    }
                    .position(point(of: dot))
            }
        }
        .frame(width: side, height: side)
        .overlay(alignment: .topLeading) {
            if let dot = plot.dots.first(where: { $0.number == hovered }) {
                tip(for: dot)
            }
        }
    }

    private var quadrants: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                tile(.ruinousEmpathy, corner: .topLeading)
                tile(.radicalCandor, corner: .topTrailing)
            }
            GridRow {
                tile(.manipulativeInsincerity, corner: .bottomLeading)
                tile(.obnoxiousAggression, corner: .bottomTrailing)
            }
        }
        .background(Color.primary.opacity(0.035))
        .overlay {
            ZStack {
                Rectangle().fill(.background).frame(width: 2)
                Rectangle().fill(.background).frame(height: 2)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    /// A quadrant, tinted more strongly towards the centre, with its name in its outer corner.
    private func tile(_ quadrant: Quadrant, corner: UnitPoint) -> some View {
        let isOverall = quadrant == plot.overall
        let centre = UnitPoint(x: 1 - corner.x, y: 1 - corner.y)
        let alignment = Alignment(horizontal: corner.x == 0 ? .leading : .trailing, vertical: corner.y == 0 ? .top : .bottom)
        return Text(quadrant.title.uppercased())
            .font(.system(size: 8, weight: isOverall ? .heavy : .semibold))
            .tracking(0.3)
            .foregroundStyle(quadrant.labelColor)
            .multilineTextAlignment(corner.x == 0 ? .leading : .trailing)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(width: side / 2, height: side / 2, alignment: alignment)
            .background(
                LinearGradient(
                    colors: [quadrant.color.opacity(isOverall ? 0.2 : 0.06), quadrant.color.opacity(isOverall ? 0.5 : 0.16)],
                    startPoint: corner, endPoint: centre)
            )
            .opacity(isOverall ? 1 : 0.3)
    }

    private func point(of dot: QuadrantPlot.Dot) -> CGPoint {
        CGPoint(x: dot.x * side, y: (1 - dot.y) * side)
    }

    /// The time and quote above the dot (below it near the top). Over the right half it hangs to the
    /// left, so it doesn't run off the card.
    private func tip(for dot: QuadrantPlot.Dot) -> some View {
        let centre = point(of: dot)
        let gap = dotSide * 0.6 + 6
        let below = centre.y < 30
        let right = dot.x > 0.5
        let anchor: Alignment = below ? (right ? .topTrailing : .top) : (right ? .bottomTrailing : .bottom)
        return (Text(dot.timestampText).monospacedDigit() + Text(verbatim: "  “\(dot.quote)”"))
            .font(.system(size: 12))
            .foregroundStyle(.white)
            .lineLimit(4)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Color(white: 0.11), in: RoundedRectangle(cornerRadius: 6))
            .frame(width: side - 10, alignment: Alignment(horizontal: anchor.horizontal, vertical: .center))
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: 0, height: 0, alignment: anchor)
            .position(x: right ? min(centre.x + 30, side + 10) : centre.x, y: below ? centre.y + gap : centre.y - gap)
            .allowsHitTesting(false)
    }
}

private struct DotView: View {
    let dot: QuadrantPlot.Dot
    let side: CGFloat
    let isHovered: Bool
    let pick: () -> Void
    @State private var cursorPushed = false

    var body: some View {
        Button(action: pick) {
            Text(verbatim: "\(dot.number)")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: side, height: side)
                .background(dot.quadrant.color, in: Circle())
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .scaleEffect(isHovered ? 1.2 : 1)
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .accessibilityLabel("Moment \(dot.number), \(dot.timestampText)")
        .onHover { hovering in
            if hovering, !cursorPushed {
                NSCursor.pointingHand.push()
                cursorPushed = true
            } else if !hovering {
                popCursor()
            }
        }
        // A dot can go (new feedback) while the pointer is on it, and then never hears it leave.
        .onDisappear(perform: popCursor)
    }

    private func popCursor() {
        if cursorPushed {
            NSCursor.pop()
            cursorPushed = false
        }
    }
}

private struct AxisTitle: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11))
            .tracking(0.44)
            .foregroundStyle(.secondary)
    }
}

extension Quadrant {
    /// The quadrant's name colour on its tint: Ruinous Empathy's orange is darkened to stay readable.
    fileprivate var labelColor: Color {
        self == .ruinousEmpathy ? Color(red: 0.72, green: 0.48, blue: 0.07) : color
    }
}
