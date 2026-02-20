import SwiftUI
import AuthenticationServices
import FirebaseAuth
import AVKit
import AVFoundation
import Photos

//
//  WOMBO_Skit_AppApp.swift
//  WOMBO Skit App
//
//  Created by Parshant Loungani on 2023-08-01.
//

//import SwiftUI
import FirebaseCore

class AppDelegate: NSObject, UIApplicationDelegate {
  func application(_ application: UIApplication,
                   didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
    FirebaseApp.configure()
    return true
  }
}

@main
struct YourApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject var appState = AppState()

    var body: some Scene {
        WindowGroup {
            NavigationView {
                OpeningScreen().environmentObject(appState)
            }
        }
    }
}


enum NetworkError: Error {
    case invalidURL
    case noData
}

class AppState: ObservableObject {
    @Published var isLoggedIn: Bool {
        didSet {
            UserDefaults.standard.set(isLoggedIn, forKey: "isLoggedIn")
        }
    }
    @Published var loggedInUser: User?
    @Published var selectedStyle: String = ""
    @Published var selectedCelebrities: [String] = []

    init() {
        self.isLoggedIn = UserDefaults.standard.bool(forKey: "isLoggedIn")
    }

    func login(email: String, password: String, completion: @escaping (Result<AuthDataResult, Error>) -> Void) {
        Auth.auth().signIn(withEmail: email, password: password) { authResult, error in
            if let error = error {
                completion(.failure(error))
            } else if let authResult = authResult {
                DispatchQueue.main.async {
                    self.isLoggedIn = true
                    self.loggedInUser = authResult.user
                }
                completion(.success(authResult))
            }
        }
    }

    func signup(email: String, password: String, completion: @escaping (Result<AuthDataResult, Error>) -> Void) {
        Auth.auth().createUser(withEmail: email, password: password) { [self] authResult, error in
            if let error = error {
                completion(.failure(error))
            } else if let authResult = authResult {
                completion(.success(authResult))
                
                
            }
        }
    }
        
    func logout() {
        do {
            try Auth.auth().signOut()
            self.isLoggedIn = false
            UserDefaults.standard.set(false, forKey: "isLoggedIn")
        } catch {
            print("Error signing out:", error)
        }
    }

}

struct VideoResponse: Codable {
    let skit_id: String?
    let state: String?
    let skit_url: String?
    let video_title: String?
    let description: String?
}

struct Dialogue: Codable {
    let speaker: String
    var speaker_text: String
}

struct SkitScriptResponse: Codable {
    let skit_id: String?
    let state: String?
    let skit_script: SkitScript?
    let dialogues: [Dialogue]? // Include the dialogues array

}

struct SkitScript: Codable {
    let dialogues: [Dialogue]
    let description: String
    let style: String
    let llm: String
}
class NetworkManager {
    static let shared = NetworkManager()
    let baseURL = "https://dev-api.luan.tools/api/skits"
    
    
    func generateVideoFromTopic(
        topic: String,
        style: String,
        selectedCelebrity: [String],
        fastMode: Bool,
        experimental: Bool,
        betaVoice: Bool,
        apiKey: String,
        completion: @escaping (Result<VideoResponse, Error>) -> Void
    ) {
        guard let url = URL(string: "\(baseURL)/generate_video_from_topic/") else {
            print("Error: Invalid URL")
            completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid URL"])))
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        let requestBody = [
            "topic": topic,
            "style": style,
            "characters": selectedCelebrity,
            "fast_mode": fastMode,
            "experimental": experimental,
            "beta_voice": betaVoice
        ] as [String : Any]
        print("Request Body:", requestBody)
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: requestBody, options: [])
        
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue(apiKey, forHTTPHeaderField: "x-api-key")
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("Request Error:", error.localizedDescription)
                completion(.failure(error))
                return
            }
            
            if let httpResponse = response as? HTTPURLResponse {
                print("Response Status Code:", httpResponse.statusCode)
                print("Response Headers:", httpResponse.allHeaderFields)
            }
            
            guard let data = data else {
                print("Error: No data received")
                completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "No data received"])))
                return
            }
            print("Raw JSON Response:", String(data: data, encoding: .utf8) ?? "Invalid JSON")
            
            do {
                let videoResponse = try JSONDecoder().decode(VideoResponse.self, from: data)
                print("Decoded Video Response:", videoResponse)
                completion(.success(videoResponse))
            } catch {
                print("Decoding error:", error)
                completion(.failure(error))
            }
            
        }.resume()
    }

    
    
    func generateVideoFromScript(
        dialogues: [[String: String]],
        description: String,
        style: String,
        llm: String,
        experimental: Bool,
        betaVoice: Bool,
        apiKey: String,
        completion: @escaping (Result<VideoResponse, Error>) -> Void
    ) {
        guard let url = URL(string: "\(baseURL)/generate_video_from_script/") else {
            print("Invalid URL")
            completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid URL"])))
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        let requestBody: [String: Any] = [
            "dialogues": dialogues,
            "description": description,
            "style": style,
            "llm": llm,
            "experimental": experimental,
            "beta_voice": betaVoice
        ]
        
        print("Request Body:", requestBody)

        request.httpBody = try? JSONSerialization.data(withJSONObject: requestBody, options: [])
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue(apiKey, forHTTPHeaderField: "x-api-key")

        print("Sending request to generate video from script...")

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("Error encountered: \(error)")
                completion(.failure(error))
                return
            }

            guard let data = data else {
                print("No data received")
                completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "No data received"])))
                return
            }

            do {
                let videoResponse = try JSONDecoder().decode(VideoResponse.self, from: data)
                print("Video generation response received: \(videoResponse)")
                completion(.success(videoResponse))
            } catch {
                print("Decoding error: \(error)")
                completion(.failure(error))
            }
        }.resume()
    }


    
    func generateScriptFromTopic(
        topic: String,
        style: String,
        characters: [String],
        fastMode: Bool,
        experimental: Bool,
        apiKey: String,
        completion: @escaping (Result<SkitScriptResponse, Error>) -> Void) {
            guard let url = URL(string: "\(baseURL)/generate_script_from_topic/") else {
                completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid URL"])))
                return
            }
            print("Request URL:", url) // Print the request URL
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.addValue("application/json", forHTTPHeaderField: "Content-Type") // Add Content-Type
            request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            let body = ["topic": topic, "style": style, "characters": characters, "fast_mode": fastMode, "experimental": experimental] as [String: Any]
            request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
            print("Request Body:", body) // Print the request body
            
            URLSession.shared.dataTask(with: request) { data, response, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                
                guard let httpResponse = response as? HTTPURLResponse else {
                    completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid response"])))
                    return
                }

                // Handle specific status codes if needed
                if httpResponse.statusCode != 200 {
                    print("Error: Unexpected status code:", httpResponse.statusCode)
                    completion(.failure(NSError(domain: "", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: "Unexpected status code"])))
                    return
                }

                guard let data = data else {
                    completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "No data received"])))
                    return
                }
                
                do {
                    let scriptResponse = try JSONDecoder().decode(SkitScriptResponse.self, from: data)
                    completion(.success(scriptResponse))
                } catch {
                    print("Decoding error: \(error)")
                    completion(.failure(error))
                }
                
            }.resume()
    }
    func getVideo(skitID: String, completion: @escaping (Result<VideoResponse, Error>) -> Void) {
        guard let url = URL(string: "\(baseURL)/video/\(skitID)/") else { // Corrected the URL path
            completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid URL"])))
            return
        }

        URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }

            guard let data = data else {
                completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "No data received"])))
                return
            }

            // Print the raw JSON response
            print("Raw JSON Response:", String(data: data, encoding: .utf8) ?? "Invalid JSON")

            do {
                let videoResponse = try JSONDecoder().decode(VideoResponse.self, from: data)
                if videoResponse.state == "completed" {
                    completion(.success(videoResponse))
                } else {
                    let delayInSeconds = 5.0
                    DispatchQueue.global().asyncAfter(deadline: .now() + delayInSeconds) {
                        self.getVideo(skitID: skitID, completion: completion)
                    }
                }
            } catch {
                print("Decoding error:", error)
                completion(.failure(error))
            }

        }.resume()
    }


    
    
    func getScript(skitID: String, completion: @escaping (Result<SkitScriptResponse, NetworkError>) -> Void) {
        let urlString = "\(baseURL)/script/\(skitID)/"
        guard let url = URL(string: urlString) else {
            completion(.failure(.invalidURL))
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        // Add any necessary headers
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")

        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            if let _ = error {
                completion(.failure(.noData))
                return
            }

            guard let data = data else {
                completion(.failure(.noData))
                return
            }

            do {
                let scriptResponse = try JSONDecoder().decode(SkitScriptResponse.self, from: data)
                if scriptResponse.state == "completed" {
                    completion(.success(scriptResponse))
                } else {
                    let delayInSeconds = 5.0
                    DispatchQueue.global().asyncAfter(deadline: .now() + delayInSeconds) {
                        self.getScript(skitID: skitID, completion: completion)
                    }
                }
            } catch {
                completion(.failure(.noData))
            }
        }
        task.resume()
    }

    
    struct CharacterResponse: Codable {
        let characters: [String]
    }
    
    func getCharacters(completion: @escaping (Result<CharacterResponse, Error>) -> Void) {
        guard let url = URL(string: "\(baseURL)/characters/") else {
            completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid URL"])))
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let data = data else {
                completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "No data received"])))
                return
            }
            
            do {
                let characterResponse = try JSONDecoder().decode(CharacterResponse.self, from: data)
                completion(.success(characterResponse))
            } catch {
                print("Decoding error: \(error)")
                completion(.failure(error))
            }
        }.resume()
    }
    
    struct StyleResponse: Codable {
        let styles: [String]
    }
    
    func getStyles(completion: @escaping (Result<StyleResponse, Error>) -> Void) {
        guard let url = URL(string: "\(baseURL)/styles/") else {
            completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid URL"])))
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let data = data else {
                completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "No data received"])))
                return
            }
            
            do {
                let styleResponse = try JSONDecoder().decode(StyleResponse.self, from: data)
                completion(.success(styleResponse))
            } catch {
                print("Decoding error: \(error)")
                completion(.failure(error))
            }
            
        }.resume()
    }
}



struct ButtonStyleModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(8)
            .shadow(color: .gray, radius: 4, x: 0, y: 2)
    }
}


   struct OpeningScreen: View {
       @EnvironmentObject var appState: AppState

       var body: some View {
           if appState.isLoggedIn {
               CreateSkitView()
           } else {
                   ZStack {
                       Color.black.edgesIgnoringSafeArea(.all) // Set the whole background to black

                       VStack {
                           Image("logo") // Replace with your actual logo asset name
                               .resizable()
                               .scaledToFit()
                               .frame(width: 319, height: 76)
                               .offset(x: 0, y: -130.50)

                           Text("Skitify")
                               .font(Font.custom("Oregano", size: 64))
                               .foregroundColor(Color(red: 0.98, green: 0.98, blue: 0.98))
                               .frame(width: 170, height: 54)
                               .offset(x: 0, y: -120)

                           NavigationLink("Login", destination: LoginView().environmentObject(appState))
                               .foregroundColor(Color.black)
                               .font(.headline)
                               .frame(width: 200, height: 50)
                               .offset(x: -0.50, y: 1.50)
                               .background(Color.white)
                               .cornerRadius(25)

                           NavigationLink("Sign Up", destination: SignupView().environmentObject(appState))
                               .foregroundColor(Color.white)
                               .font(.headline)
                               .frame(width: 200, height: 50)
                               .offset(x: -0.50, y: 1.50)
                               .background(Color.black)
                               .overlay(
                                   RoundedRectangle(cornerRadius: 25)
                                       .stroke(Color.white, lineWidth: 1)
                               )
                       }
                       .padding()
                   }
           }
       }
   }



    
    
    struct LoginView: View {
            @State private var email = ""
            @State private var password = ""
            @State private var error: String? = nil
            @EnvironmentObject var appState: AppState
            
            var body: some View {
                ZStack {
                    Color.black.edgesIgnoringSafeArea(.all)
                    
                    VStack(spacing: 16) {
                        Text("Log In")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundColor(.white)
                        
                        customTextField(placeholder: "Email", text: $email)
                        customTextField(placeholder: "Password", text: $password, isSecure: true)
                        
                        Button("Log in") {
                            appState.login(email: email, password: password) { result in
                                switch result {
                                case .success(let authDataResult):
                                    print("Login success") // Debug print
                                    self.appState.isLoggedIn = true
                                    self.appState.loggedInUser = authDataResult.user
                                case .failure(let error):
                                    print("Login error: \(error.localizedDescription)") // Debug print
                                    self.error = error.localizedDescription
                                }
                            }
                        }

                        .padding(.vertical, 12)
                        .padding(.horizontal, 32)
                        .background(Color.white)
                        .foregroundColor(.black)
                        .cornerRadius(16)
                        
                        if let error = error {
                            Text(error)
                                .foregroundColor(.red)
                        }
                    }
                    .padding(.horizontal, 32)
                }
            }
            
            func customTextField(placeholder: String, text: Binding<String>, isSecure: Bool = false) -> some View {
                ZStack(alignment: .leading) {
                    if text.wrappedValue.isEmpty {
                        Text(placeholder)
                            .foregroundColor(.white)
                            .opacity(0.75)
                            .padding(.leading)
                    }
                    
                    if isSecure {
                        SecureField("", text: text)
                            .padding()
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.2)))
                            .foregroundColor(.white)
                    } else {
                        TextField("", text: text)
                            .padding()
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.2)))
                            .foregroundColor(.white)
                    }
                }
            }
        }

      


    
    struct SignupView: View {
            @State private var email = ""
            @State private var password = ""
            @State private var error: String? = nil
            @EnvironmentObject var appState: AppState
            @State private var navigateToLogin = false // To trigger navigation

            var body: some View {
                ZStack {
                    Color.black.edgesIgnoringSafeArea(.all)

                    VStack(spacing: 16) {
                        Text("Sign Up")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundColor(.white)

                        customTextField(placeholder: "Email", text: $email)
                        customTextField(placeholder: "Password", text: $password, isSecure: true)

                        Button("Sign up") {
                            appState.signup(email: email, password: password) { result in
                                switch result {
                                case .success:
                                    self.navigateToLogin = true // Trigger navigation to login screen
                                case .failure(let error):
                                    self.error = error.localizedDescription
                                }
                            }
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 32)
                        .background(Color.white)
                        .foregroundColor(.black)
                        .cornerRadius(16)

                        if let error = error {
                            Text(error)
                                .foregroundColor(.red)
                        }
                    }
                    .padding(.horizontal, 32)
                    .background(NavigationLink("", destination: LoginView().environmentObject(appState), isActive: $navigateToLogin))

                }
            }
            
            func customTextField(placeholder: String, text: Binding<String>, isSecure: Bool = false) -> some View {
                ZStack(alignment: .leading) {
                    if text.wrappedValue.isEmpty {
                        Text(placeholder)
                            .foregroundColor(.white)
                            .opacity(0.75)
                            .padding(.leading)
                    }
                    
                    if isSecure {
                        SecureField("", text: text)
                            .padding()
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.2)))
                            .foregroundColor(.white)
                    } else {
                        TextField("", text: text)
                            .padding()
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.2)))
                            .foregroundColor(.white)
                    }
                }
            }
        }

    
    
    struct CreateSkitView: View {
            @EnvironmentObject var appState: AppState
            @Environment(\.presentationMode) var presentationMode
            @State private var topic = ""
            @State private var selectedCelebrities: Set<String> = []
            @State private var isEditingScript: Bool = false
            @State private var characters = [String]()
            @State private var styles = [String]()
            @State private var selectedStyle: String = ""
            @State private var skitID: String? = nil
            @State private var showFinalizeAndShare: Bool = false
            @State private var isEditingDialogues: Bool = false
            let networkManager = NetworkManager.shared

            var body: some View {
                ZStack {
                    Color.black.edgesIgnoringSafeArea(.all)
                    VStack {
                        HStack {
                                    Spacer()
                                        Button("Logout") {
                                            appState.logout() // Call the logout function
                                        }
                                        .padding()
                                    }
                                    Spacer()
                                }

                    VStack {
                        Text("Start a Video Skit")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundColor(.white)

                        // Topic Field with a subtle background
                        ZStack(alignment: .leading) {
                            if topic.isEmpty {
                                Text("Enter Topic Here")
                                    .foregroundColor(.gray) // Placeholder text color
                                    .padding(.leading, 8) // Padding to align with text field
                            }
                            TextField("", text: $topic)
                                .padding()
                                .background(Color.gray.opacity(0.1)) // Background color for visibility
                                .cornerRadius(8)
                                .foregroundColor(.white) // Text color when typing
                        }
                        .padding(.horizontal)


                        // Headline for celebrities
                        Text("Choose up to 5 celebrities:")
                            .font(.headline)
                            .foregroundColor(.white)

                        // Celebrity list with a scrollable area
                        ScrollView(showsIndicators: true) {
                            LazyVStack(spacing: 10) {
                                ForEach(characters, id: \.self) { celebrity in
                                    Button(action: { toggleCelebrity(celebrity: celebrity) }) {
                                        HStack {
                                            Text(celebrity)
                                                .foregroundColor(selectedCelebrities.count == 5 && !selectedCelebrities.contains(celebrity) ? .gray : .white)
                                            Spacer()
                                            if selectedCelebrities.contains(celebrity) {
                                                Image(systemName: "checkmark")
                                                    .foregroundColor(.green)
                                            }
                                        }
                                        .padding()
                                        .background(Color.white.opacity(0.1))
                                        .cornerRadius(8)
                                        .opacity(selectedCelebrities.count == 5 && !selectedCelebrities.contains(celebrity) ? 0.5 : 1.0)
                                    }
                                    .disabled(selectedCelebrities.count == 5 && !selectedCelebrities.contains(celebrity))
                                }
                            }
                            .padding()
                        }

                        Picker("Style", selection: $selectedStyle) {
                            ForEach(styles, id: \.self) { style in
                                Text(style).tag(style as String)
                            }
                        }
                        .pickerStyle(MenuPickerStyle())
                        .foregroundColor(.white)

                        Toggle("Edit Script", isOn: $isEditingScript)
                            .padding()
                            .foregroundColor(.white)

                        if isEditingScript {
                            customButton(text: "Edit Dialogues", action: {
                                if !selectedStyle.isEmpty && selectedCelebrities.count >= 1 {
                                    isEditingDialogues = true
                                }
                            }, disabled: selectedCelebrities.count < 1 || selectedStyle.isEmpty)
                        } else {
                            customButton(text: "Generate Video", action: {
                                let selectedCelebrityArray = Array(selectedCelebrities)
                                networkManager.generateVideoFromTopic(topic: topic, style: selectedStyle, selectedCelebrity: selectedCelebrityArray, fastMode: false, experimental: false, betaVoice: false, apiKey: "YOUR_API_KEY") { result in
                                    switch result {
                                    case .success(let videoResponse):
                                        print("Video Response:", videoResponse)
                                        if let skitIDResponse = videoResponse.skit_id {
                                            skitID = skitIDResponse
                                            showFinalizeAndShare = true
                                        }
                                    case .failure(let error):
                                        print(error)
                                    }
                                }
                            }, disabled: false)
                        }
                        
                        NavigationLink(destination: EditDialoguesView(topic: $topic, selectedStyle: $selectedStyle, selectedCelebrities: $selectedCelebrities).environmentObject(appState), isActive: $isEditingDialogues) {
                            EmptyView()
                        }

                        NavigationLink(destination: FinalizeAndShareView(skitID: skitID ?? ""), isActive: $showFinalizeAndShare) {
                            EmptyView()
                        }
                    }
                    .padding()
                    .onAppear {
                        networkManager.getCharacters { result in
                            switch result {
                            case .success(let characterResponse):
                                characters = characterResponse.characters
                            case .failure(let error):
                                print(error)
                            }
                        }
                        
                        networkManager.getStyles { result in
                            switch result {
                            case .success(let styleResponse):
                                styles = styleResponse.styles
                                selectedStyle = styles.first ?? ""
                            case .failure(let error):
                                print(error)
                            }
                        }
                    }
                }
            }

            private func customButton(text: String, action: @escaping () -> Void, disabled: Bool) -> some View {
                Button(action: action) {
                    Text(text)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 32)
                        .background(disabled ? Color.gray : Color.white)
                        .foregroundColor(.black)
                        .cornerRadius(16)
                }
                .disabled(disabled)
            }

            private func toggleCelebrity(celebrity: String) {
                if selectedCelebrities.count < 5 || selectedCelebrities.contains(celebrity) {
                    if selectedCelebrities.contains(celebrity) {
                        selectedCelebrities.remove(celebrity)
                    } else {
                        selectedCelebrities.insert(celebrity)
                    }
                }
            }
        }

   struct CustomTextEditor: UIViewRepresentable {
       @Binding var text: String

       func makeUIView(context: Context) -> UITextView {
           let textView = UITextView()
           textView.delegate = context.coordinator
           textView.isScrollEnabled = true
           textView.isEditable = true
           textView.isUserInteractionEnabled = true
           textView.backgroundColor = .clear // You can adjust as needed
           textView.textColor = .white // You can adjust as needed
           return textView
       }

       func updateUIView(_ uiView: UITextView, context: Context) {
           uiView.text = text
       }

       func makeCoordinator() -> Coordinator {
           Coordinator(self)
       }

       class Coordinator: NSObject, UITextViewDelegate {
           var parent: CustomTextEditor

           init(_ parent: CustomTextEditor) {
               self.parent = parent
           }

           func textViewDidChange(_ textView: UITextView) {
               parent.text = textView.text
           }
       }
   }
   

    
   struct EditDialoguesView: View {
       @EnvironmentObject var appState: AppState
       @Binding var topic: String
       @Binding var selectedStyle: String
       @Binding var selectedCelebrities: Set<String> // Add this binding
       @State private var skitID: String? = nil // State variable for skitID
       @State private var dialogues: [Dialogue] = [] // State variable for dialogues
       @State private var showFinalizeAndShare: Bool = false
       @State private var isLoadingScript = true
       
       
       let networkManager = NetworkManager.shared
       
       private func generateAndFetchScript() {
           isLoadingScript = true
           print("Generating script...") // Debug log
           networkManager.generateScriptFromTopic(topic: topic, style: selectedStyle, characters: Array(selectedCelebrities), fastMode: false, experimental: false, apiKey: "YOUR_API_KEY") { result in
               switch result {
               case .success(let generateResponse):
                   if let skitIDResponse = generateResponse.skit_id {
                       self.skitID = skitIDResponse
                       print("Script generated with skitID:", skitIDResponse) // Debug log
                       
                       // Fetch script after generation
                       print("Fetching script...") // Debug log
                       networkManager.getScript(skitID: skitIDResponse) { scriptResult in
                           switch scriptResult {
                           case .success(let scriptResponse):
                               if scriptResponse.state == "completed" {
                                   self.dialogues = scriptResponse.skit_script?.dialogues ?? []
                                   self.isLoadingScript = false
                                   print("Script fetch completed.") // Debug log
                               }
                           case .failure(let error):
                               print("Failed to get script:", error)
                               self.isLoadingScript = false
                           }
                       }
                   }
               case .failure(let error):
                   print("Failed to generate script:", error)
                   self.isLoadingScript = false
               }
           }
       }
       
       
       private func generateAndFetchVideo() {
           let dialoguesForAPI = dialogues.map { ["speaker": $0.speaker, "speaker_text": $0.speaker_text] }
           let description = "Your description here"
           let selectedStyle = "Unhinged Banter"
           let llm = "gpt-3.5-turbo"
           
           networkManager.generateVideoFromScript(
               dialogues: dialoguesForAPI,
               description: description,
               style: selectedStyle,
               llm: llm,
               experimental: false,
               betaVoice: false,
               apiKey: "YOUR_API_KEY"
           ) { result in
               switch result {
               case .success(let videoResponse):
                   print("Video Response:", videoResponse)
                   if let videoSkitID = videoResponse.skit_id {
                       skitID = videoSkitID
                       showFinalizeAndShare = true
                   }
               case .failure(let error):
                   print("Failed to generate video:", error)
               }
           }
       }
       

                  var body: some View {
                         ZStack {
                             Color.black.edgesIgnoringSafeArea(.all)

                             VStack {
                                 if isLoadingScript {
                                     Text("Generating Script...")
                                         .foregroundColor(.white)
                                     ProgressView()
                                         .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                 } else {
                                     Text("Edit Dialogues")
                                         .font(.system(size: 24, weight: .semibold))
                                         .foregroundColor(.white)

                                     ScrollView {
                                         ForEach(0..<dialogues.count, id: \.self) { index in
                                             VStack(alignment: .leading) {
                                                 Text("\(dialogues[index].speaker):")
                                                     .font(.headline)
                                                     .foregroundColor(.blue)
                                                     .padding(.leading, 8)
                                                 
                                                 CustomTextEditor(text: $dialogues[index].speaker_text)
                                                     .frame(height: 60) // You can adjust the height as needed
                                                     .background(Color.gray.opacity(0.1))
                                                     .cornerRadius(8)
                                             }
                                             .padding(.vertical, 4)
                                         }

                                     }

       
                       
                       Button("Generate Video") {
                           generateAndFetchVideo()
                       }
                       .padding(.vertical, 12)
                       .padding(.horizontal, 32)
                       .background(Color.white)
                       .foregroundColor(.black)
                       .cornerRadius(16)
                                        
                       NavigationLink(destination: FinalizeAndShareView(skitID: skitID ?? ""), isActive: $showFinalizeAndShare) {
                       EmptyView()
                   }
               }
          }            .padding()
               .onAppear {
                   generateAndFetchScript()
               }
           }
       }
   }
       
    
    
    struct FinalizeAndShareView: View {
            @EnvironmentObject var appState: AppState
            @State private var videoURL: URL? = nil
            @State private var isLoading: Bool = true // Add this state variable
            let skitID: String
            let networkManager = NetworkManager.shared
            let timer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()
            @State private var showVideoSavedAlert = false // Alert state variable
           
            
            var body: some View {
                ZStack {
                    Color.black.edgesIgnoringSafeArea(.all)
                    

                    VStack(spacing: 20) {
                        if let videoURL = videoURL {
                            Text("Your Skit is Ready")
                                .font(.largeTitle)
                                .fontWeight(.bold)
                                .foregroundColor(.white)

                            AVPlayerViewControllerRepresentable(url: videoURL)
                                                .edgesIgnoringSafeArea(.all)

                            HStack(spacing: 15) {
                                Button("Share") {
                                    shareVideo(url: videoURL)
                                }
                                .modifier(ButtonStyleModifier())

                                Button("Download") {
                                    saveVideoToPhotos(url: videoURL)
                                }
                                .modifier(ButtonStyleModifier())
                                
                                
                            }
                        } else {
                            Text(isLoading ? "Creating Magic" : "Video not generated. Please wait...")
                                .font(.largeTitle)
                                .fontWeight(.bold)
                                .foregroundColor(.white)

                            if isLoading {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            }
                        }
                    }
                    .padding()
                                    .onAppear {
                                        getVideoStatus()
                                    }
                                    .onReceive(timer) { _ in
                                        getVideoStatus()
                                    }
                                    .alert(isPresented: $showVideoSavedAlert) {
                                        Alert(title: Text("Success"), message: Text("Video saved to your photo library."), dismissButton: .default(Text("OK")))
                                    }
                                }

                            }
            
           private func customButton(title: String, action: @escaping () -> Void) -> some View {
                Button(title) {
                    action()
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 32)
                .background(Color.white)
                .foregroundColor(.black)
                .cornerRadius(16)
            }
        
            private func getVideoStatus() {
                networkManager.getVideo(skitID: skitID) { result in
                    switch result {
                    case .success(let videoResponse):
                        if videoResponse.state == "completed" {
                            if let url = URL(string: videoResponse.skit_url ?? "") {
                                videoURL = url
                                isLoading = false // Update loading state
                                timer.upstream.connect().cancel()
                            }
                        }
                    case .failure(let error):
                        print(error)
                        isLoading = false // Update loading state
                    }
                }
            }
        private func shareVideo(url: URL) {
            URLSession.shared.dataTask(with: url) { (data, response, error) in
                    guard let data = data, error == nil else {
                        print("Failed to download video:", error ?? "Unknown error")
                        return
                    }
                    
                    let temporaryURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("temp.mp4")
                    do {
                        try data.write(to: temporaryURL, options: .atomicWrite)
                        let activityViewController = UIActivityViewController(activityItems: [temporaryURL], applicationActivities: nil)
                        DispatchQueue.main.async {
                            UIApplication.shared.windows.first?.rootViewController?.present(activityViewController, animated: true, completion: nil)
                        }
                    } catch {
                        print("Failed to write video to temporary file:", error)
                    }
                }.resume()
            }
        
        private func saveVideoToPhotos(url: URL) {
            // Check authorization status
            PHPhotoLibrary.requestAuthorization { status in
                if status == .authorized {
                    self.downloadAndSaveVideo(from: url)
                } else {
                    print("Permission denied to access Photo Library.")
                }
            }
        }

        private func downloadAndSaveVideo(from url: URL) {
            let documentsUrl = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let destinationUrl = documentsUrl.appendingPathComponent("video.mp4")
            
            // Remove existing file if it exists
            try? FileManager.default.removeItem(at: destinationUrl)

            URLSession.shared.downloadTask(with: url) { (location, response, error) in
                guard let location = location else { return }
                
                do {
                    try FileManager.default.moveItem(at: location, to: destinationUrl)
                    self.saveToPhotoLibrary(url: destinationUrl)
                } catch {
                    print("An error occurred while downloading or saving the file:", error.localizedDescription)
                }
            }.resume()
        }

        private func saveToPhotoLibrary(url: URL) {
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }) { (success, error) in
                if success {
                    print("Video saved successfully.")
                    self.showVideoSavedAlert = true // Trigger the alert
                } else {
                    print("Error saving video:", String(describing: error))
                }
            }
        }
    }


    
    struct AVPlayerViewControllerRepresentable: UIViewControllerRepresentable {
            let url: URL

            func makeUIViewController(context: Context) -> AVPlayerViewController {
                let controller = AVPlayerViewController()
                controller.player = AVPlayer(url: url)
                return controller
            }

            func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
                uiViewController.player?.play() // Play the video automatically
            }
        }

    struct OpeningScreen_Previews: PreviewProvider {
        static var previews: some View {
            OpeningScreen()
        }
    }
    
    struct SignupView_Previews: PreviewProvider {
        static var previews: some View {
            SignupView()
        }
    }
    
    struct LoginView_Previews: PreviewProvider {
        static var previews: some View {
            LoginView()
        }
    }
    
    struct CreateSkitView_Previews: PreviewProvider {
        static var previews: some View {
            CreateSkitView()
        }
    }
    
    struct EditDialoguesView_Previews: PreviewProvider {
        @State static var topic = "Sample Topic"
        @State static var dialogues: [Dialogue] = []
        @State static var selectedStyle = "SomeStyle"
        @State static var selectedCelebrities: Set<String> = []
        static var skitID = "SampleSkitID" // Add this line
        @Binding var selectedCelebrities: Set<String>
        
        static var previews: some View {
            EditDialoguesView(topic: $topic, selectedStyle: $selectedStyle, selectedCelebrities: $selectedCelebrities) // Modify this line
        }
    }
    
    struct FinalizeAndShareView_Previews: PreviewProvider {
        static var previews: some View {
            FinalizeAndShareView(skitID: "3fa85f64-5717-4562-b3fc-2c963f66afa6") // Sample skitID for preview
        }
    }


