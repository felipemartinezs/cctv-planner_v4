//
//  ContentView.swift
//  CCTVPlanner
//
//  Created by Felipe Martinez  on 4/22/26.
//

import SwiftUI

struct ContentView: View {
    @Environment(StoreManager.self) private var storeManager

    var body: some View {
        NavigationStack {
            if storeManager.activeStore != nil {
                PlanView()
            } else {
                StoreListView()
            }
        }
    }
}
