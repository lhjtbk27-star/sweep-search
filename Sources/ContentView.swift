import SwiftUI
import PhotosUI

struct ContentView: View {
    @State private var image: UIImage?
    @State private var query = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var showFiles = false
    @State private var showPhotoPicker = false
    @State private var cameraUnavailable = false
    @State private var isUploading = false
    @State private var errorMessage: String?
    @State private var resultURL: URL?
    @State private var uploadTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    preview
                    sourceButtons
                    queryField
                    if let errorMessage {
                        errorCard(errorMessage)
                    }
                    Text("图片只在点「搜索」时上传到 Google，上传前自动压缩并去掉定位信息。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(20)
            }
            .navigationTitle(AppConfig.displayName)
            .safeAreaInset(edge: .bottom) { bottomBar }
            .navigationDestination(isPresented: Binding(
                get: { resultURL != nil },
                set: { if !$0 { resultURL = nil } }
            )) {
                if let resultURL {
                    ResultView(url: resultURL)
                }
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker { picked in
                    image = picked
                    errorMessage = nil
                }
                .ignoresSafeArea()
            }
            .sheet(isPresented: $showFiles) {
                ImageDocumentPicker { picked in
                    image = picked
                    errorMessage = nil
                } onFailure: { message in
                    errorMessage = message
                }
                .ignoresSafeArea()
            }
            .photosPicker(isPresented: $showPhotoPicker, selection: $photoItem, matching: .images)
            .onChange(of: photoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let picked = UIImage(data: data) {
                        image = picked
                        errorMessage = nil
                    } else {
                        errorMessage = "这张照片读不出来，换一张试试。"
                    }
                    photoItem = nil
                }
            }
            .alert("相机不可用", isPresented: $cameraUnavailable) {
                Button("好", role: .cancel) {}
            } message: {
                Text("这台设备现在用不了相机，改用相册或文件选图。")
            }
        }
    }

    // MARK: - 预览区

    @ViewBuilder
    private var preview: some View {
        if let image {
            ZStack(alignment: .topTrailing) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 380)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                Button {
                    self.image = nil
                    errorMessage = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.white, .black.opacity(0.45))
                }
                .padding(10)
                .accessibilityLabel("移除图片")
            }
        } else {
            VStack(spacing: 12) {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 52))
                    .foregroundStyle(.secondary)
                Text("拍一张，或选一张图片来搜")
                    .font(.headline)
                Text("认植物、商品、招牌、截图里的东西，都可以")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 260)
            .background(Color(.secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 16))
        }
    }

    // MARK: - 来源按钮

    private var sourceButtons: some View {
        HStack(spacing: 12) {
            sourceButton(title: "拍照", icon: "camera.fill") {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    showCamera = true
                } else {
                    cameraUnavailable = true
                }
            }
            sourceButton(title: "相册", icon: "photo.on.rectangle") {
                showPhotoPicker = true
            }
            sourceButton(title: "文件", icon: "folder") {
                showFiles = true
            }
        }
    }

    private func sourceButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title3)
                Text(title)
                    .font(.subheadline)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .buttonStyle(.bordered)
        .disabled(isUploading)
    }

    // MARK: - 补充文字

    private var queryField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("补充一句话（可选）")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            TextField("比如：这是什么植物，多久浇一次水", text: $query, axis: .vertical)
                .lineLimit(1...3)
                .textFieldStyle(.roundedBorder)
                .submitLabel(.search)
                .onSubmit { startSearch() }
        }
    }

    // MARK: - 失败卡

    private func errorCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("没搜成", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.orange)
            Text(message)
                .font(.subheadline)
            HStack(spacing: 12) {
                Button("重试") { startSearch() }
                    .buttonStyle(.borderedProminent)
                    .disabled(image == nil || isUploading)
                Button("打开网页版 Lens") {
                    if let url = URL(string: "https://lens.google.com") {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - 底部操作栏（导航层毛玻璃）

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if isUploading {
                ProgressView()
                Text("正在上传到 Google…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("取消") {
                    uploadTask?.cancel()
                }
                .buttonStyle(.bordered)
            } else {
                Button {
                    startSearch()
                } label: {
                    Label("搜索", systemImage: "magnifyingglass")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .disabled(image == nil)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    // MARK: - 搜索

    private func startSearch() {
        guard let image, !isUploading else { return }
        errorMessage = nil
        isUploading = true
        let currentQuery = query
        uploadTask = Task {
            do {
                let url = try await LensUploader.search(image: image, query: currentQuery)
                if !Task.isCancelled {
                    resultURL = url
                }
            } catch let error as URLError where error.code == .cancelled {
                // 用户取消，回到已选图状态，不报错
            } catch {
                if !Task.isCancelled {
                    errorMessage = (error as? LocalizedError)?.errorDescription
                        ?? error.localizedDescription
                }
            }
            isUploading = false
        }
    }
}

