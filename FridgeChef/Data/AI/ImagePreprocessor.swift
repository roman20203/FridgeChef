//
//  ImagePreprocessor.swift
//  FridgeChef
//
//  Created by Ben Roman on 2026-03-05.
//


import UIKit

enum ImagePreprocessor {
    static func resized(_ image: UIImage, maxDimension: CGFloat = 960) -> UIImage {
        let size = image.size
        let maxSide = max(size.width, size.height)
        guard maxSide > maxDimension else { return image }

        let scale = maxDimension / maxSide
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)

        let format = UIGraphicsImageRendererFormat.default()
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    static func jpegData(_ image: UIImage, quality: CGFloat = 0.5, maxDimension: CGFloat = 960) -> Data? {
        let resized = resized(image, maxDimension: maxDimension)
        return resized.jpegData(compressionQuality: quality)
    }
}
