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
        
        // Using the 1.5-flash model for fast image reasoning
        let model = GenerativeModel(name: "gemini-1.5-flash", apiKey: apiKey)
        
        let fileManager = FileManager.default
        guard let destBaseURL = selectedFolder,
              let desktopURL = fileManager.urls(for: .desktopDirectory, in: .userDomainMask).first else {
            statusMessage = "Error: Missing destination or desktop access."
            isProcessing = false
            return
        }
        
        do {
            let files = try fileManager.contentsOfDirectory(at: desktopURL, includingPropertiesForKeys: nil)
            var count = 0
            
            for file in files where file.lastPathComponent.lowercased().contains("screenshot") {
                statusMessage = "AI Analyzing: \(file.lastPathComponent)..."
                
                // Load the image data
                if let image = NSImage(contentsOf: file),
                   let jpegData = image.jpegData {
                    
                    // Prompt Gemini to give us a single folder name
                    let prompt = "Look at this screenshot. Give me exactly one word that describes its category for a folder name (e.g. Work, Finance, Social, Travel, Shopping). Reply with ONLY the word."
                    
                    let response = try await model.generateContent(jpegData, prompt)
                    let category = response.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Other"
                    
                    // Create the category folder
                    let targetFolder = destBaseURL.appendingPathComponent(category)
                    try fileManager.createDirectory(at: targetFolder, withIntermediateDirectories: true)
                    
                    // Copy the file
                    let destinationURL = targetFolder.appendingPathComponent(file.lastPathComponent)
                    if !fileManager.fileExists(atPath: destinationURL.path) {
                        try fileManager.copyItem(at: file, to: destinationURL)
                        count += 1
                    }
                    
                    // Free tier limit: wait 4 seconds per image to avoid 429 Too Many Requests
                    try await Task.sleep(nanoseconds: 4_000_000_000)
                }
            }
            statusMessage = "Complete! AI successfully organized \(count) screenshots."
        } catch {
            statusMessage = "Error: \(error.localizedDescription)"
        }
        isProcessing = false
    }
}

// Helper to convert NSImage to data for Gemini
extension NSImage {
    var jpegData: Data? {
        guard let tiff = tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .jpeg, properties: [:])
    }
}