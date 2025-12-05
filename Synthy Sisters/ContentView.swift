//
//  ContentView.swift
//  synthySisters
//
//  Created by Hammond, Benjamin on 12/4/25.
//

import SwiftUI
import AVFoundation

class AudioEngine {
    static let shared = AudioEngine()
    private var engine: AVAudioEngine
    private var mixer: AVAudioMixerNode
    private let maxVoices = 8
    private var availablePlayers: [AVAudioPlayerNode] = []
    
    init() {
        engine = AVAudioEngine()
        mixer = engine.mainMixerNode
        
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100.0, channels: 1)
        
        // Create a pool of player nodes
        for _ in 0..<maxVoices {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: mixer, format: format)
            availablePlayers.append(player)
        }
        
        do {
            try engine.start()
        } catch {
            print("Audio engine failed to start: \(error)")
        }
    }
    
    func playNote(_ note: String, waveType: ContentView.WaveType) {
        guard let player = availablePlayers.first else { return }
        
        let frequency = frequencyForNote(note)
        let sampleRate = 44100.0
        let duration = 0.66
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
        
        buffer.frameLength = frameCount
        guard let channelData = buffer.floatChannelData?[0] else { return }
        
        let attackTime = waveType == .triangle ? 0.05 : 0.02
        let releaseTime = waveType == .triangle ? 0.4 : 0.2
        let attackFrames = Int(sampleRate * attackTime)
        let releaseFrames = Int(sampleRate * releaseTime)
        
        for frame in 0..<Int(frameCount) {
            let time = Double(frame) / sampleRate
            
            let waveValue: Double
            switch waveType {
            case .sine:
                waveValue = sin(2.0 * .pi * frequency * time)
            case .triangle:
                // Frequency modulation for vibrato
                let vibratoRate = 3.0
                let vibratoDepth = 1.5  // Hz
                let modulation = vibratoDepth * sin(2.0 * .pi * vibratoRate * time)
                let modulatedFreq = frequency + modulation
                waveValue = sin(2.0 * .pi * modulatedFreq * time) > 0 ? 1.0 : -1.0
            }
            
            // Tremolo only for sine wave (unicorn mode)
            let tremolo: Double
            if waveType == .sine {
                let tremoloRate = 4.0
                let tremoloDepth = 0.5
                tremolo = 1.0 + tremoloDepth * sin(2.0 * .pi * tremoloRate * time)
            } else {
                tremolo = 1.0
            }
            
            var envelope = 1.0
            if frame < attackFrames {
                envelope = Double(frame) / Double(attackFrames)
            } else if frame > Int(frameCount) - releaseFrames {
                let releaseProgress = Double(Int(frameCount) - frame) / Double(releaseFrames)
                envelope = releaseProgress
            }
            
            let volume = waveType == .triangle ? 0.15 : 0.3
            channelData[frame] = Float(waveValue * envelope * tremolo * volume)
        }
        
        // Move this player to the back of the queue
        availablePlayers.removeFirst()
        
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: { [weak self] in
            // Return player to pool when done
            self?.availablePlayers.append(player)
        })
        
        if !player.isPlaying {
            player.play()
        }
    }
    
    private func frequencyForNote(_ note: String) -> Double {
        let noteMap: [String: Double] = [
            "C4": 261.63, "C#4": 277.18, "D4": 293.66, "D#4": 311.13,
            "E4": 329.63, "F4": 349.23, "F#4": 369.99, "G4": 392.00,
            "G#4": 415.30, "A4": 440.00, "A#4": 466.16, "B4": 493.88,
            "C5": 523.25
        ]
        return noteMap[note] ?? 440.0
    }
}

struct PianoKey: View {
    let note: String
    let isPressed: Bool
    
    var isBlack: Bool {
        note.contains("#")
    }
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(isBlack ? (isPressed ? Color.gray : Color.black) : (isPressed ? Color.gray.opacity(0.3) : Color.white))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.gray, lineWidth: 1)
                )
            
            if !isBlack {
                VStack {
                    Spacer()
                    Text(note.filter { !$0.isNumber })
                        .font(.caption2)
                        .foregroundColor(.gray)
                        .opacity(0.5)
                        .padding(.bottom, 8)
                }
            }
        }
        .frame(width: isBlack ? 30 : 50, height: isBlack ? 100 : 150)
    }
}

struct ContentView: View {
    private let audioEngine = AudioEngine.shared
    let whiteKeys = ["C4", "D4", "E4", "F4", "G4", "A4", "B4", "C5"]
    
    // Black keys with their position relative to white keys
    // [0] means between white key 0 and 1 (between C and D)
    let blackKeyPositions: [(note: String, afterWhiteKey: Int)] = [
        ("C#4", 0),  // Between C4 and D4
        ("D#4", 1),  // Between D4 and E4
        ("F#4", 3),  // Between F4 and G4
        ("G#4", 4),  // Between G4 and A4
        ("A#4", 5)   // Between A4 and B4
    ]
    
    @State private var pressedKey: String? = nil
    @State private var waveType: WaveType = .sine
    
    enum WaveType {
        case sine, triangle
    }
    
    var body: some View {
        VStack {
            // Wave type selector
            HStack {
                Spacer()
                Button(action: { waveType = .sine }) {
                    Text("🦄")
                        .font(.title)
                        .opacity(waveType == .sine ? 1.0 : 0.3)
                }
                .buttonStyle(.plain)
                .background(waveType == .sine ? Color.blue.opacity(0.2) : Color.clear)
                .cornerRadius(8)
                .focusable(false)

                Button(action: { waveType = .triangle }) {
                    Text("🧙‍♀️")
                        .font(.title)
                        .opacity(waveType == .triangle ? 1.0 : 0.3)
                }
                .buttonStyle(.plain)
                .background(waveType == .triangle ? Color.purple.opacity(0.2) : Color.clear)
                .cornerRadius(8)
                .focusable(false)
            }
            .padding(.horizontal)
            
            VStack {
                Text("SynthySisters 👯‍♂️")
                    .font(.title)
                    .padding()
                
                ZStack(alignment: .topLeading) {
                    // White keys
                    HStack(spacing: 0) {
                        ForEach(whiteKeys, id: \.self) { note in
                            PianoKey(note: note, isPressed: pressedKey == note)
                                .onTapGesture {
                                    pressedKey = note
                                    audioEngine.playNote(note, waveType: waveType)
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                        pressedKey = nil
                                    }
                                }
                        }
                    }
                    
                    // Black keys positioned between white keys
                    ForEach(blackKeyPositions, id: \.note) { item in
                        PianoKey(note: item.note, isPressed: pressedKey == item.note)
                            .offset(x: CGFloat(item.afterWhiteKey * 50 + 35))
                            .onTapGesture {
                                pressedKey = item.note
                                audioEngine.playNote(item.note, waveType: waveType)
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                    pressedKey = nil
                                }
                            }
                    }
                }
                .padding()
            }
        }
    }
}
