import AppKit
import SwiftUI

/// A narrow responder-chain bridge for the nonactivating shelf panel.
/// SwiftUI owns the query and requests focus for each logical presentation,
/// including reopenings that reuse a native view during an outgoing transition.
struct CommandBarSearchField: NSViewRepresentable {
    @Binding var text: String
    let focusRequestID: UUID
    var canRequestFocus: () -> Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    func makeNSView(context: Context) -> SearchTextField {
        let field = SearchTextField(string: text)
        field.delegate = context.coordinator
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 13)
        field.textColor = .labelColor
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        updateNSView(field, context: context)
        return field
    }

    func updateNSView(_ field: SearchTextField, context: Context) {
        context.coordinator.text = $text
        let hasMarkedText = (field.currentEditor() as? NSTextView)?.hasMarkedText() == true
        if field.stringValue != text, !hasMarkedText {
            field.stringValue = text
        }
        let label = AppLocalization.string("Search actions")
        field.placeholderString = label
        field.setAccessibilityLabel(label)
        field.canRequestFocus = canRequestFocus
        field.requestFocus(for: focusRequestID)
    }

    static func dismantleNSView(_ field: SearchTextField, coordinator: Coordinator) {
        field.delegate = nil
        field.canRequestFocus = { false }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            text.wrappedValue = field.stringValue
        }
    }

    final class SearchTextField: NSTextField {
        var canRequestFocus: () -> Bool = { true }
        private var focusRequestID: UUID?

        func requestFocus(for id: UUID) {
            guard focusRequestID != id else { return }
            focusRequestID = id
            focusAfterMounting()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            focusAfterMounting()
        }

        private func focusAfterMounting() {
            guard let attachedWindow = window, let requestID = focusRequestID else { return }
            DispatchQueue.main.async { [weak self, weak attachedWindow] in
                guard let self, let attachedWindow,
                      window === attachedWindow,
                      focusRequestID == requestID,
                      canRequestFocus() else { return }
                attachedWindow.makeFirstResponder(self)
            }
        }
    }
}
