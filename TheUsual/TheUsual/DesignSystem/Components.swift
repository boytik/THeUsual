import SwiftUI

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.dsButton)
            .foregroundStyle(DS.onPrimary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 12)
            .background(DS.primary, in: RoundedRectangle(cornerRadius: DS.buttonRadius))
            .opacity(enabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.dsButton)
            .foregroundStyle(DS.text)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 12)
            .background(DS.raised, in: RoundedRectangle(cornerRadius: DS.buttonRadius))
            .overlay(RoundedRectangle(cornerRadius: DS.buttonRadius).stroke(DS.border))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SurfaceCard<Content: View>: View {
    var raised = false
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(raised ? AnyShapeStyle(DS.raisedGradient) : AnyShapeStyle(DS.surface),
                        in: RoundedRectangle(cornerRadius: DS.radius))
            .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(Color.white.opacity(0.07)))
    }
}

/// Order-ticket silhouette: rounded card with semicircular notches on both sides.
struct TicketShape: Shape {
    var notchY: CGFloat = 0.62
    var notchRadius: CGFloat = 8
    var corner: CGFloat = DS.radius

    func path(in rect: CGRect) -> Path {
        let y = rect.minY + rect.height * notchY
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + corner, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - corner, y: rect.minY))
        p.addArc(center: CGPoint(x: rect.maxX - corner, y: rect.minY + corner), radius: corner,
                 startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX, y: y - notchRadius))
        p.addArc(center: CGPoint(x: rect.maxX, y: y), radius: notchRadius,
                 startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: true)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - corner))
        p.addArc(center: CGPoint(x: rect.maxX - corner, y: rect.maxY - corner), radius: corner,
                 startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX + corner, y: rect.maxY))
        p.addArc(center: CGPoint(x: rect.minX + corner, y: rect.maxY - corner), radius: corner,
                 startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX, y: y + notchRadius))
        p.addArc(center: CGPoint(x: rect.minX, y: y), radius: notchRadius,
                 startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: true)
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + corner))
        p.addArc(center: CGPoint(x: rect.minX + corner, y: rect.minY + corner), radius: corner,
                 startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}

struct DashedDivider: View {
    var body: some View {
        Line()
            .stroke(DS.border, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .frame(height: 1)
    }
    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: rect.minX, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return p
        }
    }
}

struct Avatar: View {
    let name: String
    let colorIndex: Int
    var size: CGFloat = 40
    var image: UIImage? = nil

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Text(Person.initials(of: name))
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundStyle(DS.onPrimary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(DS.avatarPalette[colorIndex % DS.avatarPalette.count])
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(shape.stroke(Color.white.opacity(0.1)))
        .accessibilityHidden(true)
    }
}

struct PersonAvatar: View {
    @Environment(Store.self) private var store
    let person: Person
    var size: CGFloat = 40

    var body: some View {
        Avatar(name: person.name, colorIndex: person.colorIndex, size: size, image: store.photo(for: person.id))
    }
}

enum TagTone { case neutral, positive, negative, accent }

struct Tag: View {
    let text: String
    var systemImage: String? = nil
    var tone: TagTone = .neutral

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage { Image(systemName: systemImage).font(.caption2.weight(.semibold)) }
            Text(text).font(.dsCaption.weight(.medium))
        }
        .foregroundStyle(fg)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(bg, in: Capsule())
    }

    private var fg: Color {
        switch tone {
        case .neutral: DS.secondary
        case .positive: DS.positive
        case .negative: DS.negative
        case .accent: DS.primarySolid
        }
    }
    private var bg: Color {
        switch tone {
        case .neutral: DS.raised
        case .positive: DS.positiveSurface
        case .negative: DS.negativeSurface
        case .accent: DS.selected.opacity(0.6)
        }
    }
}

struct SelectChip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isOn { Image(systemName: "checkmark").font(.caption.weight(.bold)) }
                Text(title).font(.dsBody.weight(.medium))
            }
            .foregroundStyle(isOn ? DS.text : DS.secondary)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(isOn ? DS.selected : DS.surface, in: RoundedRectangle(cornerRadius: DS.chipRadius))
            .overlay(RoundedRectangle(cornerRadius: DS.chipRadius).stroke(isOn ? DS.primarySolid.opacity(0.5) : DS.border))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct SegmentedPicker<T: Hashable>: View {
    let options: [T]
    @Binding var selection: T
    let label: (T) -> String

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.self) { option in
                Button { selection = option } label: {
                    Text(label(option))
                        .font(.dsBody.weight(.medium))
                        .foregroundStyle(selection == option ? DS.text : DS.secondary)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(selection == option ? DS.selected : .clear, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == option ? .isSelected : [])
            }
        }
        .padding(4)
        .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.chipRadius))
        .overlay(RoundedRectangle(cornerRadius: DS.chipRadius).stroke(DS.border))
    }
}

struct DSTextField: View {
    let label: String
    @Binding var text: String
    var prompt: String = ""
    var axis: Axis = .horizontal

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.dsCaption).foregroundStyle(DS.muted)
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(DS.muted.opacity(0.7)), axis: axis)
                .font(.dsBody)
                .foregroundStyle(DS.text)
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.fieldRadius))
                .overlay(RoundedRectangle(cornerRadius: DS.fieldRadius).stroke(DS.border))
        }
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: AnyView? = nil
    var body: some View {
        HStack {
            Text(title).font(.dsSection).foregroundStyle(DS.text)
            Spacer()
            trailing
        }
    }
}

struct EmptyState: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(DS.primarySolid)
                .frame(width: 72, height: 72)
                .background(DS.surface, in: RoundedRectangle(cornerRadius: 20))
            Text(title).font(.dsSection).foregroundStyle(DS.text)
            Text(message).font(.dsBody).foregroundStyle(DS.secondary).multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action).buttonStyle(PrimaryButtonStyle()).padding(.top, 8)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }
}

extension View {
    func screenBackground() -> some View {
        background(DS.background.ignoresSafeArea())
    }
}
