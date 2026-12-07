import SwiftUI

/// A slider that shows its value while dragging but saves it only when the
/// drag ends. Saving restarts or reloads the module, which must not happen
/// on every step of a drag.
struct CommittingSlider: View {
    let value: Double
    let range: ClosedRange<Double>
    let step: Double
    let label: (Double) -> String
    let commit: (Double) -> Void
    @State private var draft: Double?

    var body: some View {
        HStack {
            Slider(value: Binding(get: { draft ?? value }, set: { draft = $0.rounded() }),
                   in: range, step: step) { editing in
                if !editing, let d = draft {
                    if d != value { commit(d) }
                    draft = nil
                }
            }
            Text(label(draft ?? value))
                .monospacedDigit()
                .frame(width: 50, alignment: .trailing)
        }
    }
}
