import AVFoundation
import SwiftUI
import Combine

public final class AudioEngineManager: ObservableObject {
    public enum NoiseColor: CaseIterable {
        case brown, pink, white, blue, violet

        public var displayName: String {
            switch self {
            case .brown: return "Brown"
            case .pink: return "Pink"
            case .white: return "White"
            case .blue: return "Blue"
            case .violet: return "Violet"
            }
        }
    }

    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var volume: Float = 0.5
    @Published public private(set) var color: NoiseColor = .white

    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode!

    private let sampleRate: Double

    public init() {
        let output = engine.outputNode
        let format = output.inputFormat(forBus: 0)
        sampleRate = format.sampleRate

        // Filter state container
        struct FilterState {
            // Brownian filter state
            var brownState: Float = 0

            // Pink noise filter states (Paul Kellet's method)
            var pink_b0: Float = 0
            var pink_b1: Float = 0
            var pink_b2: Float = 0
            var pink_b3: Float = 0
            var pink_b4: Float = 0
            var pink_b5: Float = 0
            var pink_b6: Float = 0

            // Blue/violet previous sample
            var prevInput: Float = 0
        }

        var filterState = FilterState()

        sourceNode = AVAudioSourceNode { _, _, frameCount, audioBufferList -> OSStatus in
            guard let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList) else {
                return noErr
            }

            // Prepare constants for filters
            let brownA: Float = 0.997
            let brownB: Float = 1 - brownA

            // Pink filter coefficients (Paul Kellet)
            let pinkCoeffs = (
                b0: 0.99886,
                b1: 0.99332,
                b2: 0.96900,
                b3: 0.86650,
                b4: 0.55000,
                b5: -0.7616
            )
            let pinkGain: Float = 0.11
            let pinkOffset: Float = 0.55

            let blueA: Float = 0.997

            let volume = self.volume
            let color = self.color

            for frame in 0..<Int(frameCount) {
                // Generate white noise sample in [-1,1]
                let whiteSample = Float.random(in: -1...1)

                var sample: Float

                switch color {
                case .white:
                    sample = whiteSample

                case .brown:
                    // y[n] = a * y[n-1] + b * x[n], bounded
                    filterState.brownState = brownA * filterState.brownState + brownB * whiteSample
                    sample = filterState.brownState * 3.5 // Scale to roughly [-1,1]

                case .pink:
                    // Paul Kellet's pink noise approximation
                    filterState.pink_b0 = pinkCoeffs.b0 * filterState.pink_b0 + whiteSample * 0.0555179
                    filterState.pink_b1 = pinkCoeffs.b1 * filterState.pink_b1 + whiteSample * 0.0750759
                    filterState.pink_b2 = pinkCoeffs.b2 * filterState.pink_b2 + whiteSample * 0.1538520
                    filterState.pink_b3 = pinkCoeffs.b3 * filterState.pink_b3 + whiteSample * 0.3104856
                    filterState.pink_b4 = pinkCoeffs.b4 * filterState.pink_b4 + whiteSample * 0.5329522
                    filterState.pink_b5 = pinkCoeffs.b5 * filterState.pink_b5 - whiteSample * 0.0168980
                    let pinkSum = filterState.pink_b0 + filterState.pink_b1 + filterState.pink_b2 + filterState.pink_b3 + filterState.pink_b4 + filterState.pink_b5 + filterState.pink_b6 + whiteSample * 0.5362
                    filterState.pink_b6 = whiteSample * 0.115926
                    sample = pinkGain * pinkSum + pinkOffset
                    sample = (sample * 2) - 1 // Normalize roughly to [-1,1]

                case .blue:
                    // y[n] = x[n] - a * x[n-1]
                    sample = whiteSample - blueA * filterState.prevInput
                    filterState.prevInput = whiteSample
                    sample *= 0.5 // reduce gain

                case .violet:
                    // y[n] = x[n] - x[n-1] (differentiator)
                    sample = whiteSample - filterState.prevInput
                    filterState.prevInput = whiteSample
                    sample *= 0.25 // reduce gain to avoid clipping
                }

                // Apply volume
                sample *= volume

                // Clip to [-1, 1]
                if sample > 1 { sample = 1 }
                else if sample < -1 { sample = -1 }

                // Write sample to all channels (stereo)
                for buffer in ablPointer {
                    let ptr = buffer.mData?.assumingMemoryBound(to: Float.self)
                    ptr?[frame] = sample
                }
            }

            return noErr
        }

        engine.attach(sourceNode)
        engine.connect(sourceNode, to: engine.outputNode, format: engine.outputNode.outputFormat(forBus: 0))
    }

    public func start() {
        if isRunning { return }
        do {
            try engine.start()
            DispatchQueue.main.async {
                self.isRunning = true
            }
        } catch {
            // handle error silently
        }
    }

    public func stop() {
        if !isRunning { return }
        engine.pause()
        DispatchQueue.main.async {
            self.isRunning = false
        }
    }

    public func setVolume(_ volume: Float) {
        let clipped = min(max(volume, 0), 1)
        DispatchQueue.main.async {
            self.volume = clipped
        }
    }

    public func setColor(_ color: NoiseColor) {
        DispatchQueue.main.async {
            self.color = color
        }
    }
}
