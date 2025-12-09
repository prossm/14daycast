import SwiftUI
import CoreLocation

struct ManualLocationEntryView: View {
    @EnvironmentObject var locationManager: LocationManager
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var searchResults: [CLPlacemark] = []
    @State private var isSearching = false
    
    var body: some View {
        NavigationView {
            VStack {
                SearchBar(text: $searchText, onSearchButtonClicked: performSearch)
                
                if isSearching {
                    HStack {
                        ProgressView()
                            .scaleEffect(0.8)
                        Text("Searching...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                }
                
                List(searchResults, id: \.location?.coordinate.latitude) { placemark in
                    LocationResultRow(placemark: placemark) {
                        Task {
                            locationManager.selectPlacemark(placemark)
                            try? await Task.sleep(nanoseconds: 100_000_000)
                            dismiss()
                        }
                    }
                }
                
                if searchResults.isEmpty && !searchText.isEmpty && !isSearching {
                    VStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 40))
                            .foregroundColor(.gray)
                        Text("No locations found")
                            .font(.headline)
                            .foregroundColor(.secondary)
                        Text("Try searching for a city, state, or address")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                    Spacer()
                }
                
                Spacer()
            }
            .navigationTitle("Search Location")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func performSearch() {
        guard !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        
        isSearching = true
        locationManager.searchLocation(query: searchText) { results in
            self.searchResults = results
            self.isSearching = false
        }
    }
}

struct SearchBar: View {
    @Binding var text: String
    let onSearchButtonClicked: () -> Void
    
    var body: some View {
        HStack {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.gray)

                TextField("Enter city, state, or address", text: $text)
                    .textFieldStyle(.plain)
                    .onSubmit {
                        onSearchButtonClicked()
                    }

                if !text.isEmpty {
                    Button("Clear") {
                        text = ""
                    }
                    .foregroundColor(.gray)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(.systemGray6))
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
            )
            
            Button("Search") {
                onSearchButtonClicked()
            }
            .buttonStyle(.borderedProminent)
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal)
        .padding(.top)
    }
}

struct LocationResultRow: View {
    let placemark: CLPlacemark
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 4) {
                Text(placemark.name ?? "Unknown")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                if let locality = placemark.locality,
                   let state = placemark.administrativeArea {
                    Text("\(locality), \(state)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                if let country = placemark.country {
                    Text(country)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                if let location = placemark.location {
                    Text("Lat: \(String(format: "%.4f", location.coordinate.latitude)), Lon: \(String(format: "%.4f", location.coordinate.longitude))")
                        .font(.caption2)
                        .foregroundColor(.gray)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
    }
}

struct LocationSettingsView: View {
    @EnvironmentObject var locationManager: LocationManager
    @Environment(\.dismiss) private var dismiss
    @State private var showingManualEntry = false
    
    var body: some View {
        NavigationView {
            List {
                Section("Current Location") {
                    if let savedLocation = locationManager.savedLocation {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(savedLocation.displayName)
                                .font(.headline)
                            
                            Text("Lat: \(String(format: "%.4f", savedLocation.location.coordinate.latitude)), Lon: \(String(format: "%.4f", savedLocation.location.coordinate.longitude))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Text(savedLocation.isManual ? "Manual Entry" : "Device Location")
                                .font(.caption2)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(savedLocation.isManual ? Color.blue : Color.green)
                                .foregroundColor(.white)
                                .cornerRadius(4)
                        }
                        .padding(.vertical, 4)
                    } else {
                        Text("No location set")
                            .foregroundColor(.secondary)
                    }
                }
                
                Section("Change Location") {
                    Button(action: {
                        locationManager.switchToAutomaticLocation()
                        dismiss()
                    }) {
                        HStack {
                            Image(systemName: "location")
                                .foregroundColor(.blue)
                            Text("Use Current Device Location")
                            Spacer()
                            if locationManager.locationMode == .automatic && !(locationManager.savedLocation?.isManual ?? true) {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                    
                    Button(action: {
                        showingManualEntry = true
                    }) {
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.blue)
                            Text("Search for Location")
                            Spacer()
                            if locationManager.savedLocation?.isManual ?? false {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                }
                
                Section {
                    Button("Clear Location", role: .destructive) {
                        locationManager.clearLocation()
                        dismiss()
                    }
                }
            }
            .navigationTitle("Location Settings")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showingManualEntry) {
            ManualLocationEntryView()
                .environmentObject(locationManager)
                .onDisappear {
                    if locationManager.userLocation != nil {
                        dismiss()
                    }
                }
        }
    }
}