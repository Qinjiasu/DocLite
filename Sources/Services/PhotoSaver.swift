import Photos
import UIKit

/// 把导出的图片保存到系统相册（只申请「添加」权限）。
/// 传入原始 JPEG 数据时先落到临时文件再入库，保证相册里就是压缩后的那一份字节。
enum PhotoSaver {
    static func save(data: Data, fileName: String, completion: @escaping (Bool) -> Void) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            DispatchQueue.main.async { completion(false) }
            return
        }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { completion(false) }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
            }, completionHandler: { success, _ in
                try? FileManager.default.removeItem(at: url)
                DispatchQueue.main.async { completion(success) }
            })
        }
    }

    /// 批量把多张 JPEG 存入相册，全部完成后回主线程报告成功张数。
    static func saveAll(_ items: [(data: Data, fileName: String)], completion: @escaping (Int) -> Void) {
        guard !items.isEmpty else {
            DispatchQueue.main.async { completion(0) }
            return
        }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { completion(0) }
                return
            }
            let group = DispatchGroup()
            let counter = CounterBox()
            for item in items {
                let url = FileManager.default.temporaryDirectory.appendingPathComponent(item.fileName)
                do {
                    try item.data.write(to: url, options: .atomic)
                } catch {
                    continue
                }
                group.enter()
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
                }, completionHandler: { success, _ in
                    try? FileManager.default.removeItem(at: url)
                    if success { counter.increment() }
                    group.leave()
                })
            }
            group.notify(queue: .main) {
                completion(counter.value)
            }
        }
    }

    private final class CounterBox {
        private let lock = NSLock()
        private var count = 0

        func increment() {
            lock.lock()
            count += 1
            lock.unlock()
        }

        var value: Int {
            lock.lock()
            defer { lock.unlock() }
            return count
        }
    }

    static func save(image: UIImage, completion: @escaping (Bool) -> Void) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { completion(false) }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }, completionHandler: { success, _ in
                DispatchQueue.main.async { completion(success) }
            })
        }
    }
}
