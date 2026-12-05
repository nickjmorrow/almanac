import SwiftUI
#if os(iOS)
import UIKit.UIGestureRecognizerSubclass
#endif

extension View {
    /// Calls `onSwipe` with 1 for a swipe toward later dates (leftward) and -1 toward earlier ones.
    /// Touch only: the Mac steps with the toolbar and arrow keys.
    func onSidewaysSwipe(_ onSwipe: @escaping (Int) -> Void) -> some View {
        #if os(iOS)
        gesture(SidewaysSwipe(onSwipe: onSwipe))
        #else
        self
        #endif
    }
}

#if os(iOS)
/// A UIKit pan, so a swipe that starts on a row or cell cancels its tap instead of also opening it.
private struct SidewaysSwipe: UIGestureRecognizerRepresentable {
    private static let minimumTravel: CGFloat = 60

    let onSwipe: (Int) -> Void

    func makeUIGestureRecognizer(context _: Context) -> SidewaysPanRecognizer { SidewaysPanRecognizer() }

    func handleUIGestureRecognizerAction(_ recognizer: SidewaysPanRecognizer, context _: Context) {
        guard recognizer.state == .ended else { return }
        let across = recognizer.translation(in: recognizer.view).x
        if abs(across) > Self.minimumTravel { onSwipe(across < 0 ? 1 : -1) }
    }
}

/// A pan that gives up as soon as the finger heads up or down, leaving that to the scroll view.
private final class SidewaysPanRecognizer: UIPanGestureRecognizer {
    private static let sidewaysRatio: CGFloat = 2

    private var touchDown: CGPoint?

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        touchDown = touches.first?.location(in: view)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        if state == .possible, let touchDown, let now = touches.first?.location(in: view),
           abs(now.y - touchDown.y) * Self.sidewaysRatio > abs(now.x - touchDown.x) {
            state = .failed
            return
        }
        super.touchesMoved(touches, with: event)
    }
}
#endif
