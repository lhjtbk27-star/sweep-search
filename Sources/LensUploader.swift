import UIKit

/// Google Lens 上传通道（2026-12-22 实测）：
/// POST lens.google.com/v3/upload?stcs=<ms>&processed_image_dimensions=W,H&hl=zh-CN[&q=文字]
/// multipart 字段 encoded_image -> 303，Location 为 google.com/search?vsrid=... 结果页。
enum LensError: LocalizedError {
    case invalidImage
    case network(String)
    case rejected(Int)
    case noResultURL

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "这张图片读不出来，换一张试试。"
        case .network(let detail):
            return "连不上 Google（\(detail)）。检查一下网络，或 Loon 分流有没有覆盖 lens.google.com 和 www.google.com。"
        case .rejected(let code):
            return "Google 拒绝了这次上传（HTTP \(code)），稍后再试。"
        case .noResultURL:
            return "上传完成但没拿到结果页地址，再试一次。"
        }
    }
}

/// 拦住 303 跳转，我们只要 Location，不在 URLSession 里把结果页下载一遍。
private final class RedirectBlocker: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum LensUploader {

    /// 摆正方向、压到长边 ≤1600、重绘成新位图（EXIF/GPS 随之去掉），输出 JPEG。
    static func prepareJPEG(from image: UIImage) -> (data: Data, width: Int, height: Int)? {
        let maxSide: CGFloat = 1600
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(1, maxSide / max(size.width, size.height))
        let target = CGSize(width: (size.width * scale).rounded(),
                            height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        let redrawn = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        var quality: CGFloat = 0.85
        var data = redrawn.jpegData(compressionQuality: quality)
        while let d = data, d.count > 8_000_000, quality > 0.4 {
            quality -= 0.15
            data = redrawn.jpegData(compressionQuality: quality)
        }
        guard let jpeg = data else { return nil }
        return (jpeg, Int(target.width), Int(target.height))
    }

    /// 上传并返回结果页 URL。图片只在这里、点搜索后才离开手机。
    static func search(image: UIImage, query: String) async throws -> URL {
        guard let prepared = prepareJPEG(from: image) else {
            throw LensError.invalidImage
        }

        var components = URLComponents()
        components.scheme = "https"
        components.host = "lens.google.com"
        components.path = "/v3/upload"
        var items = [
            URLQueryItem(name: "stcs", value: String(Int(Date().timeIntervalSince1970 * 1000))),
            URLQueryItem(name: "processed_image_dimensions",
                         value: "\(prepared.width),\(prepared.height)"),
            URLQueryItem(name: "hl", value: "zh-CN"),
        ]
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            items.append(URLQueryItem(name: "q", value: trimmed))
        }
        components.queryItems = items
        guard let url = components.url else { throw LensError.noResultURL }

        let boundary = "SweepSearch-\(UUID().uuidString)"
        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"encoded_image\"; filename=\"image.jpg\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(prepared.data)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("multipart/form-data; boundary=\(boundary)",
                         forHTTPHeaderField: "Content-Type")
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 27_3 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/27.3 Mobile/15E148 Safari/604.1",
                         forHTTPHeaderField: "User-Agent")
        request.httpBody = body

        let config = URLSessionConfiguration.ephemeral
        let session = URLSession(configuration: config)
        let response: URLResponse
        do {
            (_, response) = try await session.data(for: request, delegate: RedirectBlocker())
        } catch let error as URLError where error.code == .cancelled {
            throw error
        } catch let error as URLError {
            throw LensError.network(Self.describe(error))
        } catch {
            throw LensError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw LensError.noResultURL
        }
        guard http.statusCode == 303 || http.statusCode == 302 else {
            throw LensError.rejected(http.statusCode)
        }
        guard let location = http.value(forHTTPHeaderField: "Location"),
              let resultURL = URL(string: location),
              let host = resultURL.host,
              host.hasSuffix("google.com") else {
            throw LensError.noResultURL
        }
        return resultURL
    }

    private static func describe(_ error: URLError) -> String {
        switch error.code {
        case .notConnectedToInternet: return "当前无网络"
        case .timedOut: return "请求超时"
        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            return "域名解析/连接失败"
        case .networkConnectionLost: return "连接中断"
        default: return error.localizedDescription
        }
    }
}
