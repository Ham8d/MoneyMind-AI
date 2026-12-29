import SwiftUI

/// Fluid iOS 27-inspired animated voice recording orb driven by real AVAudioRecorder power levels.
struct VoiceOrbView: View {
    let isListening: Bool
    let isProcessing: Bool
    let powerLevel: Float // 0.0 ... 1.0
    let onTap: () -> Void

    @State private var spinAngle: Double = 0
    @State private var idlePulse = false

    private var activeScale: CGFloat {
        guard isListening else { return idlePulse ? 1.03 : 0.98 }
        return 1.0 + CGFloat(powerLevel) * 0.24
    }

    var body: some View {
        Button(action: onTap) {
            ZStack {
                // Outer acoustic pulse ring 1
                Circle()
                    .fill(MoneyMindTheme.accent.opacity(isListening ? 0.10 : 0.04))
                    .frame(width: 196, height: 196)
                    .scaleEffect(isListening ? 1.0 + CGFloat(powerLevel) * 0.32 : (idlePulse ? 1.06 : 0.95))
                    .animation(.spring(response: 0.28, dampingFraction: 0.65), value: powerLevel)
                    .animation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true), value: idlePulse)

                // Inner acoustic ring 2
                Circle()
                    .fill(MoneyMindTheme.accent.opacity(isListening ? 0.18 : 0.08))
                    .frame(width: 152, height: 152)
                    .scaleEffect(activeScale)
                    .animation(.spring(response: 0.22, dampingFraction: 0.6), value: powerLevel)

                // Subtle glass halo
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 124, height: 124)
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.8), lineWidth: 1.5)
                    )
                    .shadow(color: MoneyMindTheme.accent.opacity(isListening ? 0.35 : 0.18), radius: 22, y: 10)

                // Core gradient orb
                Circle()
                    .fill(
                        isListening
                        ? LinearGradient(colors: [Color(hex: "#EF4444"), Color(hex: "#F97316")], startPoint: .topLeading, endPoint: .bottomTrailing)
                        : MoneyMindTheme.aiGradient
                    )
                    .frame(width: 106, height: 106)
                    .rotationEffect(.degrees(isProcessing ? spinAngle : 0))
                    .scaleEffect(isListening ? 1.0 + CGFloat(powerLevel) * 0.08 : 1.0)

                // Center icon
                if isProcessing {
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(1.3)
                } else {
                    Image(systemName: isListening ? "stop.fill" : "mic.fill")
                        .font(.system(size: isListening ? 28 : 34, weight: .semibold))
                        .foregroundStyle(.white)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(isProcessing)
        .onAppear {
            idlePulse = true
        }
        .onChange(of: isProcessing) { _, processing in
            if processing {
                withAnimation(.linear(duration: 2.0).repeatForever(autoreverses: false)) {
                    spinAngle = 360
                }
            } else {
                spinAngle = 0
            }
        }
    }
}
