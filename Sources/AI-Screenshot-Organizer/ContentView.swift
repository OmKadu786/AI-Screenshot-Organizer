import SwiftUI
import GoogleGenerativeAI

struct ContentView: View {
    @State private var statusMessage = "1. Select Destination Folder\n2. Click Start AI Sort"
    @State private var selectedFolder: URL?
    @State private var isProcessing = false

    var body: some View {
        VStack(spacing: 25) {
            Image(systemName: isProcessing ? "brain.head.profile" : "sparkles.rectangle.stack")
                .font(.system(size: 60))
                .foregroundColor(.blue)
                .symbolEffect(.bounce, value: isProcessing)
            
            Text("AI Screenshot Sorter")
                .font(.title).bold()
            
            if let folder = selectedFolder {
                Text("Archiving to: \(folder.lastPathComponent)")
                    .font(.subheadline).foregroundColor(.secondary)
            }
            
            HStack(spacing: 15) {
                Button("Select Destination") {
                    selectFolder()
                }
                .buttonStyle(.bordered)
                
                Button(isProcessing ? "Processing..." : "Start AI Sort") {
                    Task {
                        await runAIArchiver()
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedFolder == nil || isProcessing)
            }
            
            Text(statusMessage)
                .font(.footnote)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .frame(width: 450, height: 400)
    }

    // --- HELPER FUNCTIONS ---

    func selectFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        
        if panel.runModal() == .OK {
            selectedFolder = panel.url
            statusMessage = "Destination set. Ready to analyze desktop."
        }
    }

    func runAIArchiver() async {
        isProcessing = true
        let apiKey = APIConfig.geminiKey
        
        // Use gemini-1.5-flash for the fastest image classification
        let model = GenerativeModel(name: "gemini-1.5-flash", apiKey: apiKey)
        
        let fileManager = FileManager.default
        guard let destBaseURL = selectedFolder,
              let desktopURL = fileManager.urls(for: .desktopDirectory, in: .userDomainMask).first else {
            statusMessage = "Error: Access denied."
            isProcessing = false
            return
        }
        
        do {
            let files = try fileManager.contentsOfDirectory(at: desktopURL, includingPropertiesForKeys: nil)
            
            // Filter only for screenshots
            let screenshots = files.filter { $0.lastPathComponent.lowercased().contains("screenshot") }
            var count = 0
            
            for file in screenshots {
                statusMessage = "AI Analyzing (\(count + 1)/\(screenshots.count)): \(file.lastPathComponent)..."
                
                if let image = NSImage(contentsOf: file),
                   let jpegData = image.jpegData {
                    
                    let prompt = "Look at this screenshot. Categorize it into exactly one folder name (e.g. Work, Finance, Social, Travel, Shopping). Reply with ONLY the word."
                    
                    // --- THE FIX: MULTIMODAL INPUT ---
                    // We explicitly wrap the text and image into an array of Parts
                    let response = try await model.generateContent([
                        ModelContent.Part.text(prompt),
                        ModelContent.Part.data(mimetype: "image/jpeg", jpegData)
                    ])
                    
                    let category = response.text?.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines) ?? "Other"
                    
                    // Create the Folder
                    let targetFolder = destBaseURL.appendingPathComponent(category)
                    try fileManager.createDirectory(at: targetFolder, withIntermediateDirectories: true)
                    
                    // Copy File (Safely)
                    let destinationURL = targetFolder.appendingPathComponent(file.lastPathComponent)
                    if !fileManager.fileExists(atPath: destinationURL.path) {
                        try fileManager.copyItem(at: file, to: destinationURL)
                        count += 1
                    }
                    
                    // --- RATE LIMITING ---
                    // Free tier = 15 requests per minute. We wait 4.1 seconds to be safe.
                    try await Task.sleep(nanoseconds: 4_100_000_000)
                }
            }
            statusMessage = "Complete! AI organized \(count) screenshots."
        } catch {
            statusMessage = "AI Error: \(error.localizedDescription)"
            print("Debug Info: \(error)")
        }
        isProcessing = false
    }
}

// --- EXTENSIONS ---

extension NSImage {
    var jpegData: Data? {
        guard let tiff = tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .jpeg, properties: [:])
    }
}