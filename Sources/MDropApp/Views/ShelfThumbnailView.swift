import AppKit
import MDropCore
import SwiftUI

struct ShelfThumbnailView: View {
    let item: ShelfItemRecord
    var size: CGSize
    var cornerRadius: CGFloat = 8

    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(AppPreferences.reduceMotionKey) private var reduceShelfMotion = false
    @State private var image: NSImage?

    private var reduceMotion: Bool {
        reduceShelfMotion
            || systemReduceMotion
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    var body: some View {
        Group {
            switch item.payload {
            case .file:
                filePreview
            case .text:
                cardBadgePreview(symbol: "text.quote")
            case .url:
                cardBadgePreview(symbol: "link")
            }
        }
        .frame(width: size.width, height: size.height)
        .task(id: taskIdentity) {
            guard let url = item.fileURL else { return }
            let loaded = await ThumbnailService.shared.thumbnail(
                for: url,
                size: size,
                scale: displayScale
            )
            if reduceMotion {
                image = loaded
            } else {
                withAnimation(.easeOut(duration: 0.16)) {
                    image = loaded
                }
            }
        }
        .accessibilityLabel(item.displayName)
    }

    @ViewBuilder
    private var filePreview: some View {
        if let image {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            Image(nsImage: fallbackFileImage)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .foregroundStyle(.secondary)
        }
    }

    private func cardBadgePreview(symbol: String) -> some View {
        let cardWidth = max(36, min(size.width * 0.88, size.height * 0.78))
        let cardHeight = max(40, size.height * 0.86)
        let cardRadius = min(13, cardWidth * 0.20)
        let cardShape = RoundedRectangle(cornerRadius: cardRadius, style: .continuous)

        return ZStack {
            cardShape
                .fill(
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color.white.opacity(0.16), Color.white.opacity(0.08)]
                            : [Color.white.opacity(0.95), Color.white.opacity(0.82)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    cardShape.strokeBorder(
                        colorScheme == .dark
                            ? Color.white.opacity(0.20)
                            : Color.black.opacity(0.08),
                        lineWidth: 0.75
                    )
                }

            VStack(spacing: cardHeight * 0.10) {
                Image(systemName: symbol)
                    .font(.system(size: max(14, cardWidth * 0.34), weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(accent)

                VStack(spacing: 3.5) {
                    Capsule(style: .continuous)
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.22 : 0.14))
                        .frame(width: cardWidth * 0.54, height: 2.5)
                    Capsule(style: .continuous)
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.09))
                        .frame(width: cardWidth * 0.36, height: 2.5)
                }
            }
        }
        .frame(width: cardWidth, height: cardHeight)
    }

    private var taskIdentity: String {
        [
            item.id.uuidString,
            String(Int(size.width)),
            String(Int(size.height)),
            String(Int(displayScale))
        ].joined(separator: "-")
    }

    private var fallbackFileImage: NSImage {
        guard let url = item.fileURL else {
            return NSImage(
                systemSymbolName: "exclamationmark.triangle",
                accessibilityDescription: item.displayName
            ) ?? NSImage()
        }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}
