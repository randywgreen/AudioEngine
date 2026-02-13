//
//  ContentView.swift
//  AudioEngine
//
//  Created by RANDY GREEN on 2/12/26.
//

import SwiftUI
import Combine

struct ContentView: View {
    @StateObject private var engine = AudioEngineManager()
    
    private let colors: [AudioEngineManager.NoiseColor] = [.brown, .pink, .white, .blue, .violet]
    
    private func enumIndex(for color: AudioEngineManager.NoiseColor) -> Double {
        Double(colors.firstIndex(of: color) ?? 0)
    }
    
    private func color(forIndex index: Double) -> AudioEngineManager.NoiseColor {
        let i = Int(round(index))
        guard i >= 0 && i < colors.count else { return .brown }
        return colors[i]
    }
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Audio Engine Relaxation")
                .font(.title)
            
            HStack(spacing: 40) {
                Button("Start") {
                    engine.start()
                }
                .disabled(engine.isRunning)
                
                Button("Stop") {
                    engine.stop()
                }
                .disabled(!engine.isRunning)
            }
            
            VStack(spacing: 8) {
                Text("Volume: \(Int(engine.volume * 100))%")
                Slider(value: Binding(
                    get: { Double(engine.volume) },
                    set: { engine.setVolume(Float($0)) }
                ), in: 0...1)
            }
            
            VStack(spacing: 8) {
                Text("Frequency (Color): \(engine.color.displayName)")
                Slider(
                    value: Binding(
                        get: { enumIndex(for: engine.color) },
                        set: {
                            engine.color = color(forIndex: $0)
                        }
                    ),
                    in: 0...4,
                    step: 1
                )
                .accessibilityLabel("Frequency")
            }
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
