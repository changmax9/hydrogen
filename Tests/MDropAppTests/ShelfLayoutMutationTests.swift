import AppKit
import MDropCore
import Testing
@testable import MDropApp

@MainActor
@Suite("Shelf layout mutations", .serialized)
struct ShelfLayoutMutationTests {
    @Test(
        "Removing all items during a dock morph settles as an empty shelf",
        arguments: [(false, false), (false, true), (true, false), (true, true)],
        [(1, false), (1, true), (3, false), (3, true)]
    )
    func emptyingShelfCancelsLayoutTransition(
        directionAndPhase: (Bool, Bool),
        countAndMotion: (Int, Bool)
    ) async throws {
        let (undocking, duringFadeIn) = directionAndPhase
        let (itemCount, reduceMotion) = countAndMotion
        _ = NSApplication.shared
        let items = (0..<itemCount).map { ShelfItemRecord.text("Item \($0)") }
        let controller = ShelfPanelController(
            shelf: ShelfRecord(
                items: items,
                presentationState: undocking ? .docked : .compact,
                dockedEdge: undocking ? .left : nil
            ),
            location: CGPoint(x: 500, y: 500),
            animatesInitialAppearance: false,
            onDrop: { _ in }, onChange: {}, onClose: {}
        )
        defer { controller.close() }

        let targetState: ShelfPresentationState = undocking ? .compact : .docked
        let timing = ShelfLayoutTransitionTiming.resolve(
            profile: .reference,
            reduceMotion: reduceMotion
        )
        controller.beginLayoutTransition(
            to: targetState,
            dockedEdge: undocking ? nil : .left,
            targetFrame: CGRect(
                x: undocking ? 350 : 0,
                y: 300,
                width: undocking ? 198 : 92,
                height: undocking ? 207 : 250
            ),
            timing: timing
        )
        let transitionID = try #require(controller.store.layoutTransitionID)
        if duringFadeIn {
            controller.completeLayoutFadeOut(for: transitionID)
            controller.layoutTargetDidMount(for: transitionID)
        }

        controller.store.remove(Set(items.map(\.id)))
        controller.refreshSize()

        // Completions from the old morph may still arrive after the removal.
        controller.completeLayoutFadeOut(for: transitionID)
        controller.layoutTargetDidMount(for: transitionID)
        controller.completeLayoutFrameAnimation(for: transitionID)
        controller.completeLayoutFadeIn(for: transitionID)

        #expect(controller.store.shelf.presentationState == .empty)
        #expect(!controller.store.isLayoutTransitioning)
        #expect(controller.store.isLayoutContentVisible)
        #expect(controller.store.pendingPresentationState == nil)
        #expect(controller.store.layoutTransitionID == nil)

        // Also wait beyond the old recovery deadline, so stale frame/recovery
        // work cannot resurrect the populated layout or its accessory panel.
        try await Task.sleep(for: .seconds(1))
        let emptySize = ShelfMotionProfile.reference.emptyPanel
        #expect(controller.store.shelf.presentationState == .empty)
        #expect(abs(controller.panel.frame.width - emptySize.width) < 0.5)
        #expect(abs(controller.panel.frame.height - emptySize.height) < 0.5)
        #expect(controller.panel.childWindows?.isEmpty ?? true)
    }
}
