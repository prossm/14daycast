import Foundation
import CoreLocation
import SwiftUI

enum LocationMode {
    case automatic
    case manual
}

struct SavedLocation {
    let location: CLLocation
    let displayName: String
    let isManual: Bool
}

class LocationManager: NSObject, ObservableObject {
    private let locationManager = CLLocationManager()
    private let geocoder = CLGeocoder()
    
    @Published var userLocation: CLLocation?
    @Published var savedLocation: SavedLocation?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var locationMode: LocationMode = .automatic
    
    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        
        authorizationStatus = locationManager.authorizationStatus
        
        loadSavedLocation()
    }
    
    func requestLocation() {
        isLoading = true
        errorMessage = nil
        
        switch authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.requestLocation()
        case .denied, .restricted:
            errorMessage = "Location access denied. Please enable it in Settings."
            isLoading = false
        @unknown default:
            errorMessage = "Unknown location authorization status."
            isLoading = false
        }
    }
    
    func setManualLocation(latitude: Double, longitude: Double, displayName: String) {
        isLoading = true
        errorMessage = nil
        
        let location = CLLocation(latitude: latitude, longitude: longitude)
        let savedLoc = SavedLocation(location: location, displayName: displayName, isManual: true)
        
        self.userLocation = location
        self.savedLocation = savedLoc
        self.locationMode = .manual
        self.isLoading = false
        
        saveLocation(savedLoc)
    }
    
    func searchLocation(query: String, completion: @escaping ([CLPlacemark]) -> Void) {
        geocoder.geocodeAddressString(query) { placemarks, error in
            DispatchQueue.main.async {
                if let error = error {
                    self.errorMessage = "Failed to find location: \(error.localizedDescription)"
                    completion([])
                } else {
                    completion(placemarks ?? [])
                }
            }
        }
    }
    
    func selectPlacemark(_ placemark: CLPlacemark) {
        guard let location = placemark.location else {
            errorMessage = "Invalid location selected"
            return
        }
        
        let displayName = formatPlacemarkName(placemark)
        setManualLocation(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            displayName: displayName
        )
    }
    
    private func formatPlacemarkName(_ placemark: CLPlacemark) -> String {
        var components: [String] = []
        
        if let name = placemark.name {
            components.append(name)
        }
        if let locality = placemark.locality {
            components.append(locality)
        }
        if let state = placemark.administrativeArea {
            components.append(state)
        }
        if let country = placemark.country {
            components.append(country)
        }
        
        return components.joined(separator: ", ")
    }
    
    private func saveLocation(_ savedLoc: SavedLocation) {
        UserDefaults.standard.set(savedLoc.location.coordinate.latitude, forKey: "userLatitude")
        UserDefaults.standard.set(savedLoc.location.coordinate.longitude, forKey: "userLongitude")
        UserDefaults.standard.set(savedLoc.displayName, forKey: "locationDisplayName")
        UserDefaults.standard.set(savedLoc.isManual, forKey: "isManualLocation")
        UserDefaults.standard.set(Date(), forKey: "lastLocationUpdate")
    }
    
    private func loadSavedLocation() {
        let latitude = UserDefaults.standard.double(forKey: "userLatitude")
        let longitude = UserDefaults.standard.double(forKey: "userLongitude")
        let displayName = UserDefaults.standard.string(forKey: "locationDisplayName") ?? "Unknown Location"
        let isManual = UserDefaults.standard.bool(forKey: "isManualLocation")
        
        if latitude != 0 && longitude != 0 {
            let location = CLLocation(latitude: latitude, longitude: longitude)
            userLocation = location
            savedLocation = SavedLocation(location: location, displayName: displayName, isManual: isManual)
            locationMode = isManual ? .manual : .automatic
        }
    }
    
    func clearLocation() {
        userLocation = nil
        savedLocation = nil
        UserDefaults.standard.removeObject(forKey: "userLatitude")
        UserDefaults.standard.removeObject(forKey: "userLongitude")
        UserDefaults.standard.removeObject(forKey: "locationDisplayName")
        UserDefaults.standard.removeObject(forKey: "isManualLocation")
        UserDefaults.standard.removeObject(forKey: "lastLocationUpdate")
    }
    
    func switchToAutomaticLocation() {
        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            locationMode = .automatic
            requestLocation()
        } else {
            locationMode = .automatic
            requestLocation()
        }
    }
}

extension LocationManager: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        
        DispatchQueue.main.async {
            self.userLocation = location
            self.isLoading = false
            
            let savedLoc = SavedLocation(
                location: location,
                displayName: "Current Location",
                isManual: false
            )
            self.savedLocation = savedLoc
            self.saveLocation(savedLoc)
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.isLoading = false
            self.errorMessage = "Failed to get location: \(error.localizedDescription)"
        }
    }
    
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        DispatchQueue.main.async {
            self.authorizationStatus = manager.authorizationStatus
            
            switch manager.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways:
                if self.userLocation == nil {
                    self.requestLocation()
                }
            case .denied, .restricted:
                self.errorMessage = "Location access denied. Please enable it in Settings."
                self.isLoading = false
            default:
                break
            }
        }
    }
}