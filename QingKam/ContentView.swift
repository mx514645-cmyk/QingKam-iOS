import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var camera = CameraModel()
    @State private var mode: FrameMode = .xpan
    @State private var filter: FilmFilter = .hsNatural
    @State private var frameStyle: FrameStyle = .sprocket
    @State private var dateStamp = true
    @State private var grain: Double = 0.3
    @State private var contrast: Double = 0
    @State private var showGrid = true
    @State private var exposure: Double = 0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if camera.permissionDenied {
                permissionView
            } else {
                previewArea
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    topBar
                        .background(Color.black.opacity(0.45))
                    Spacer()
                    VStack(spacing: 0) {
                        filterStrip
                        controlRow
                        tuneRow
                        shutterRow
                    }
                    .background(Color.black.opacity(0.55))
                }
            }

            if let message = camera.statusMessage {
                VStack {
                    Spacer()
                    Text(message)
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.72))
                        .clipShape(Capsule())
                        .padding(.bottom, 150)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: camera.statusMessage)
        .onAppear { camera.configureAndStart() }
        .onDisappear { camera.stop() }
        .onChange(of: camera.statusMessage) { message in
            guard message != nil else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                if camera.statusMessage == message {
                    camera.statusMessage = nil
                }
            }
        }
    }

    // MARK: - Top bar with frame mode switch

    private var topBar: some View {
        VStack(spacing: 10) {
            HStack {
                Text("青Kam")
                    .font(.headline)
                    .foregroundColor(.white)
                Spacer()
                Text(mode.title)
                    .font(.subheadline)
                    .foregroundColor(.orange)
            }

            HStack(spacing: 8) {
                ForEach(FrameMode.allCases) { item in
                    Button {
                        mode = item
                    } label: {
                        Text(item.shortTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(mode == item ? .black : .white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(mode == item ? Color.orange : Color.white.opacity(0.14))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    // MARK: - Preview with frame overlay

    private var previewArea: some View {
        GeometryReader { geo in
            let frame = frameRect(in: geo.size)
            ZStack {
                CameraPreview(session: camera.session)
                    .saturation(filter.previewSaturation)
                    .contrast(filter.previewContrast)
                    .brightness(filter.previewBrightness)

                // Dim everything outside the shooting frame.
                Path { path in
                    path.addRect(CGRect(origin: .zero, size: geo.size))
                    path.addRect(frame)
                }
                .fill(Color.black.opacity(0.62), style: FillStyle(eoFill: true))

                if showGrid {
                    Path { path in
                        for i in 1...2 {
                            let x = frame.minX + frame.width * CGFloat(i) / 3
                            path.move(to: CGPoint(x: x, y: frame.minY))
                            path.addLine(to: CGPoint(x: x, y: frame.maxY))
                            let y = frame.minY + frame.height * CGFloat(i) / 3
                            path.move(to: CGPoint(x: frame.minX, y: y))
                            path.addLine(to: CGPoint(x: frame.maxX, y: y))
                        }
                    }
                    .stroke(Color.white.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [6, 6]))
                }

                Rectangle()
                    .stroke(Color.white.opacity(0.9), lineWidth: 1.5)
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
            }
            .clipped()
        }
        .frame(maxHeight: .infinity)
    }

    private func frameRect(in size: CGSize) -> CGRect {
        let ratio = mode.previewRatio
        var width = size.width
        var height = width / ratio
        if height > size.height {
            height = size.height
            width = height * ratio
        }
        return CGRect(x: (size.width - width) / 2,
                      y: (size.height - height) / 2,
                      width: width,
                      height: height)
    }

    // MARK: - Film filter strip

    private var filterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(FilmFilter.allCases) { item in
                    Button {
                        filter = item
                    } label: {
                        Text(item.title)
                            .font(.subheadline)
                            .foregroundColor(filter == item ? .black : .white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(filter == item ? Color.white : Color.white.opacity(0.14))
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    // MARK: - Lens / exposure / frame controls

    private var controlRow: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                ForEach(camera.availableLenses) { lens in
                    Button {
                        camera.switchLens(to: lens)
                    } label: {
                        Text(lens.label)
                            .font(.footnote.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize()
                            .foregroundColor(camera.currentLens == lens ? .orange : .white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.white.opacity(0.14))
                            .clipShape(Capsule())
                    }
                }
            }

            HStack(spacing: 6) {
                Text("EV")
                    .font(.footnote)
                    .foregroundColor(.white.opacity(0.8))
                Slider(value: $exposure, in: -2...2, step: 0.1)
                    .tint(.orange)
                    .onChange(of: exposure) { value in
                        camera.setExposureBias(Float(value))
                    }
            }

            Button {
                showGrid.toggle()
            } label: {
                Text("构图")
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundColor(showGrid ? .black : .white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(showGrid ? Color.orange : Color.white.opacity(0.14))
                    .clipShape(Capsule())
            }

            Button {
                frameStyle = frameStyle.next
            } label: {
                Text(frameStyle.title)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundColor(frameStyle == .none ? .white : .black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(frameStyle == .none ? Color.white.opacity(0.14) : Color.orange)
                    .clipShape(Capsule())
            }

            Button {
                dateStamp.toggle()
            } label: {
                Text("日期")
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundColor(dateStamp ? .black : .white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(dateStamp ? Color.orange : Color.white.opacity(0.14))
                    .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }

    // MARK: - Grain / contrast fine-tune

    private var tuneRow: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                Text("颗粒")
                    .font(.footnote)
                    .foregroundColor(.white.opacity(0.8))
                Slider(value: $grain, in: 0...1, step: 0.05)
                    .tint(.orange)
            }
            HStack(spacing: 6) {
                Text("对比")
                    .font(.footnote)
                    .foregroundColor(.white.opacity(0.8))
                Slider(value: $contrast, in: -0.3...0.3, step: 0.02)
                    .tint(.orange)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
    }

    // MARK: - Shutter row

    private var shutterRow: some View {
        HStack {
            Group {
                if let photo = camera.lastPhoto {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.white.opacity(0.5), lineWidth: 1)
                        )
                } else {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.white.opacity(0.12))
                        .frame(width: 52, height: 52)
                }
            }
            .frame(width: 72, alignment: .leading)

            Spacer()

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                camera.capture(mode: mode, filter: filter, frameStyle: frameStyle, dateStamp: dateStamp, grain: grain, contrast: contrast)
            } label: {
                ZStack {
                    Circle()
                        .stroke(Color.white, lineWidth: 4)
                        .frame(width: 78, height: 78)
                    Circle()
                        .fill(camera.isCapturing ? Color.gray : Color.orange)
                        .frame(width: 64, height: 64)
                }
            }
            .disabled(camera.isCapturing)

            Spacer()

            Text(filter.title)
                .font(.footnote)
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 72, alignment: .trailing)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 18)
    }

    // MARK: - Permission denied

    private var permissionView: some View {
        VStack(spacing: 16) {
            Text("需要相机权限")
                .font(.title3.weight(.semibold))
                .foregroundColor(.white)
            Text("青Kam 没有相机权限就没法拍照，去设置里打开一下。")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.8))
                .multilineTextAlignment(.center)
            Button("打开设置") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(.headline)
            .foregroundColor(.black)
            .padding(.horizontal, 22)
            .padding(.vertical, 11)
            .background(Color.orange)
            .clipShape(Capsule())
        }
        .padding(28)
    }
}
