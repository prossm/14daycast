import SwiftUI

struct ContentView: View {
    @EnvironmentObject var locationManager: LocationManager
    @EnvironmentObject var notificationManager: NotificationManager
    @StateObject private var weatherService = WeatherService()
    @State private var showingLocationSetup = false
    
    var body: some View {
        NavigationView {
            VStack {
                if locationManager.userLocation != nil {
                    RadarView()
                        .environmentObject(weatherService)
                } else {
                    LocationSetupView()
                }
            }
            .navigationTitle("14-Day Weather Radar")
            .onAppear {
                if locationManager.userLocation == nil {
                    showingLocationSetup = true
                }
                weatherService.notificationManager = notificationManager
            }
        }
    }
}

struct LocationSetupView: View {
    @EnvironmentObject var locationManager: LocationManager
    @State private var showingManualEntry = false
    
    var body: some View {
        VStack(spacing: 30) {
            Image(systemName: "location.circle")
                .font(.system(size: 80))
                .foregroundColor(.blue)
            
            Text("Welcome to Weather Radar")
                .font(.title)
                .fontWeight(.bold)
            
            Text("We need your location to provide accurate weather forecasts and storm alerts for your area.")
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            VStack(spacing: 15) {
                Button("Use Current Location") {
                    locationManager.requestLocation()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                
                Button("Enter Location Manually") {
                    showingManualEntry = true
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            
            if let errorMessage = locationManager.errorMessage {
                Text(errorMessage)
                    .foregroundColor(.red)
                    .font(.caption)
                    .padding(.horizontal)
            }
        }
        .padding()
        .sheet(isPresented: $showingManualEntry) {
            ManualLocationEntryView()
                .environmentObject(locationManager)
        }
    }
}


#Preview {
    ContentView()
        .environmentObject(LocationManager())
        .environmentObject(NotificationManager())
}