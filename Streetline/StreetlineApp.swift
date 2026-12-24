//
//  StreetlineApp.swift
//  Streetline
//
//  Created by Nathan Smith on 11/20/25.
//

import SwiftUI
import FirebaseCore
#if DEBUG
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage
#endif

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        #if DEBUG
        if DemoBackend.isEnabled {
            DemoBackend.configure()
            return true
        }
        #endif
        FirebaseApp.configure()
        return true
    }
}

#if DEBUG
/// Points the app at local Firebase emulators. Launch with `-UseFirebaseEmulator YES`.
/// Uses a `demo-` project ID, which never maps to a real Firebase project.
private enum DemoBackend {
    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: "UseFirebaseEmulator")
    }
    
    static func configure() {
        guard let options = FirebaseOptions.defaultOptions() else {
            preconditionFailure("GoogleService-Info.plist is missing")
        }
        options.projectID = "demo-streetline"
        options.storageBucket = "demo-streetline.appspot.com"
        FirebaseApp.configure(options: options)
        
        let host = "127.0.0.1"
        Auth.auth().useEmulator(withHost: host, port: 9099)
        // Start every demo signed out, so a saved session never carries over between runs.
        try? Auth.auth().signOut()
        let settings = FirestoreSettings()
        settings.host = "\(host):8080"
        settings.isSSLEnabled = false
        settings.cacheSettings = MemoryCacheSettings()
        Firestore.firestore().settings = settings
        Storage.storage().useEmulator(withHost: host, port: 9199)
    }
}
#endif

@main
struct StreetlineApp: App {
    // register app delegate for Firebase setup
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var viewModel = LoginViewModel()
    @StateObject private var activityService = ActivityService()
    
    var body: some Scene {
        WindowGroup {
            NavigationView {
                if !viewModel.hasResolvedAuth {
                    Color.black.ignoresSafeArea()
                } else if viewModel.isLoggedIn {
                    if viewModel.needsUsernameSetup {
                        SetUsernameView()
                    } else {
                        HomeView()
                    }
                } else {
                    Login()
                }
            }
            .navigationViewStyle(.stack)
            .background(Color.black.ignoresSafeArea())
            .environmentObject(viewModel)
            .environmentObject(activityService)
            .task {
                await viewModel.restoreSession()
            }
            .onChange(of: viewModel.isLoggedIn) { _, isLoggedIn in
                if isLoggedIn, !viewModel.needsUsernameSetup {
                    activityService.startListening()
                } else {
                    activityService.stopListening()
                }
            }
            .onChange(of: viewModel.needsUsernameSetup) { _, needsUsername in
                if viewModel.isLoggedIn, !needsUsername {
                    activityService.startListening()
                }
            }
            .onAppear {
                if viewModel.isLoggedIn, !viewModel.needsUsernameSetup {
                    activityService.startListening()
                }
            }
        }
    }
}
