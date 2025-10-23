//
//  ContentView.swift
//  QLTest
//
//  Created by Lucas Salton Cardinali on 23/10/2025.
//

import QuickLook
import SwiftUI

struct ContentView: View {
	@StateObject private var viewModel = ImagePreviewViewModel()

	var body: some View {
		NavigationStack {
			VStack {
				Button("View Remote Image") {
					viewModel.loadRemoteImage(from: "https://picsum.photos/200/300")
				}
				.disabled(viewModel.isDownloading)

				if viewModel.isDownloading {
					ProgressView("Downloading...")
				}

				if let error = viewModel.error {
					Text("Error: \(error)")
						.foregroundColor(.red)
				}
			}
			.navigationTitle("Image Viewer")
			.navigationDestination(isPresented: $viewModel.showPreview) {
				if let url = viewModel.localURL {
					QuickLookPreview(url: url)
						.navigationBarTitleDisplayMode(.inline)
						.ignoresSafeArea()
				}
			}
		}
	}
}

@MainActor
class ImagePreviewViewModel: ObservableObject {
	@Published var isDownloading = false
	@Published var localURL: URL?
	@Published var showPreview = false
	@Published var error: String?

	func loadRemoteImage(from urlString: String) {
		guard let remoteURL = URL(string: urlString) else {
			error = "Invalid URL"
			return
		}

		isDownloading = true
		error = nil

		URLSession.shared.downloadTask(with: remoteURL) { [weak self] tempURL, response, error in
			guard let self = self else { return }

			DispatchQueue.main.async {
				self.isDownloading = false
			}

			guard let tempURL = tempURL, error == nil else {
				DispatchQueue.main.async {
					self.error = error?.localizedDescription ?? "Download failed"
				}
				return
			}

			let cachesPath = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
			let fileName = response?.suggestedFilename ?? UUID().uuidString + ".jpg"
			let destinationURL = cachesPath.appendingPathComponent(fileName)

			do {
				if FileManager.default.fileExists(atPath: destinationURL.path) {
					try FileManager.default.removeItem(at: destinationURL)
				}
				try FileManager.default.moveItem(at: tempURL, to: destinationURL)

				DispatchQueue.main.async {
					self.localURL = destinationURL
					self.showPreview = true
				}
			} catch {
				DispatchQueue.main.async {
					self.error = error.localizedDescription
				}
			}
		}.resume()
	}
}

struct QuickLookPreview: UIViewControllerRepresentable {
	let url: URL

	func makeUIViewController(context: Context) -> QLPreviewController {
		let controller = QLPreviewController()
		controller.dataSource = context.coordinator
		return controller
	}

	func updateUIViewController(_: QLPreviewController, context _: Context) {}

	func makeCoordinator() -> Coordinator {
		Coordinator(self)
	}

	class Coordinator: NSObject, QLPreviewControllerDataSource {
		let parent: QuickLookPreview

		init(_ parent: QuickLookPreview) {
			self.parent = parent
		}

		func numberOfPreviewItems(in _: QLPreviewController) -> Int {
			return 1
		}

		func previewController(_: QLPreviewController, previewItemAt _: Int) -> QLPreviewItem {
			return parent.url as QLPreviewItem
		}
	}
}
