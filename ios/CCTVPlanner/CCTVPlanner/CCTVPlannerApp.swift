//
//  CCTVPlannerApp.swift
//  CCTVPlanner
//
//  Created by Felipe Martinez  on 4/22/26.
//

import SwiftUI

@main
struct CCTVPlannerApp: App {
    @State private var storeManager = StoreManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(storeManager)
        }
    }
}
