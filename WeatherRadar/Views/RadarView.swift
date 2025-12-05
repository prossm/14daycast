import SwiftUI
import MapKit

struct RadarView: View {
    @EnvironmentObject var weatherService: WeatherService
    @EnvironmentObject var locationManager: LocationManager
    @State private var selectedDay = 0
    @State private var isLoading = false
    @State private var showingForecastDetail = false
    @State private var showingLocationSettings = false
    @State private var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194),
        span: MKCoordinateSpan(latitudeDelta: 2.0, longitudeDelta: 2.0)
    )
    
    var body: some View {
        VStack(spacing: 0) {
            MapView(region: $region, weatherData: weatherService.weatherData)
                .frame(height: UIScreen.main.bounds.height * 0.6)
                .overlay(
                    VStack {
                        if isLoading {
                            ProgressView("Loading forecast...")
                                .padding()
                                .background(Color.black.opacity(0.7))
                                .cornerRadius(10)
                                .foregroundColor(.white)
                        }
                        
                        Spacer()
                        
                        VStack {
                            HStack {
                                if let savedLocation = locationManager.savedLocation {
                                    VStack(alignment: .leading) {
                                        Text(savedLocation.displayName)
                                            .font(.caption)
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color.black.opacity(0.6))
                                            .cornerRadius(8)
                                        
                                        if savedLocation.isManual {
                                            Button("Change Location") {
                                                showingLocationSettings = true
                                            }
                                            .font(.caption2)
                                            .foregroundColor(.blue)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 2)
                                            .background(Color.white)
                                            .cornerRadius(6)
                                        }
                                    }
                                }
                                
                                Spacer()
                            }
                            .padding(.top)
                            .padding(.leading)
                            
                            Spacer()
                            
                            HStack {
                                Spacer()
                                Button(action: {
                                    showingForecastDetail.toggle()
                                }) {
                                    Image(systemName: "list.bullet")
                                        .font(.title2)
                                        .foregroundColor(.white)
                                        .padding()
                                        .background(Color.blue)
                                        .clipShape(Circle())
                                }
                                .padding()
                            }
                        }
                    }
                )
            
            ForecastTimelineView(
                selectedDay: $selectedDay,
                forecastData: weatherService.forecastData
            )
            .frame(height: UIScreen.main.bounds.height * 0.4)
        }
        .onAppear {
            if let location = locationManager.userLocation {
                region.center = location.coordinate
                loadWeatherData(for: location)
            }
        }
        .onChange(of: locationManager.userLocation) { location in
            if let location = location {
                region.center = location.coordinate
                loadWeatherData(for: location)
            }
        }
        .sheet(isPresented: $showingForecastDetail) {
            ForecastDetailView(forecastData: weatherService.forecastData)
        }
        .sheet(isPresented: $showingLocationSettings) {
            LocationSettingsView()
                .environmentObject(locationManager)
        }
    }
    
    private func loadWeatherData(for location: CLLocation) {
        isLoading = true
        Task {
            await weatherService.fetchWeatherData(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude
            )
            DispatchQueue.main.async {
                self.isLoading = false
            }
        }
    }
}

struct MapView: UIViewRepresentable {
    @Binding var region: MKCoordinateRegion
    let weatherData: [WeatherDataPoint]
    
    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.mapType = .satellite
        mapView.showsUserLocation = true
        return mapView
    }
    
    func updateUIView(_ mapView: MKMapView, context: Context) {
        mapView.setRegion(region, animated: true)
        
        mapView.removeOverlays(mapView.overlays)
        
        for dataPoint in weatherData {
            if dataPoint.precipitationIntensity > 0 {
                let overlay = WeatherOverlay(
                    coordinate: dataPoint.coordinate,
                    intensity: dataPoint.precipitationIntensity
                )
                mapView.addOverlay(overlay)
            }
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, MKMapViewDelegate {
        var parent: MapView
        
        init(_ parent: MapView) {
            self.parent = parent
        }
        
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let weatherOverlay = overlay as? WeatherOverlay {
                return WeatherOverlayRenderer(overlay: weatherOverlay)
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}

struct ForecastTimelineView: View {
    @Binding var selectedDay: Int
    let forecastData: [DailyForecast]
    
    var body: some View {
        VStack {
            Text("14-Day Forecast")
                .font(.headline)
                .padding(.top)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 15) {
                    ForEach(0..<min(14, forecastData.count), id: \.self) { index in
                        ForecastDayCard(
                            forecast: forecastData[index],
                            isSelected: selectedDay == index
                        )
                        .onTapGesture {
                            selectedDay = index
                        }
                    }
                }
                .padding(.horizontal)
            }
            
            if selectedDay < forecastData.count {
                ForecastDetailCard(forecast: forecastData[selectedDay])
                    .padding()
            }
        }
        .background(Color(.systemGroupedBackground))
    }
}

struct ForecastDayCard: View {
    let forecast: DailyForecast
    let isSelected: Bool
    
    var body: some View {
        VStack(spacing: 8) {
            Text(forecast.date, style: .date)
                .font(.caption)
                .fontWeight(.medium)
            
            Image(systemName: forecast.weatherIcon)
                .font(.title2)
                .foregroundColor(forecast.precipitationProbability > 0.3 ? .blue : .orange)
            
            VStack(spacing: 2) {
                Text("\(Int(forecast.maxTemperature))°")
                    .font(.caption)
                    .fontWeight(.bold)
                Text("\(Int(forecast.minTemperature))°")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            if forecast.precipitationProbability > 0.1 {
                Text("\(Int(forecast.precipitationProbability * 100))%")
                    .font(.caption2)
                    .foregroundColor(.blue)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .frame(width: 70)
        .background(isSelected ? Color.blue.opacity(0.2) : Color.clear)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
        )
    }
}

struct ForecastDetailCard: View {
    let forecast: DailyForecast
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(forecast.date, style: .date)
                    .font(.title2)
                    .fontWeight(.bold)
                Spacer()
                Image(systemName: forecast.weatherIcon)
                    .font(.title)
                    .foregroundColor(forecast.precipitationProbability > 0.3 ? .blue : .orange)
            }
            
            HStack {
                VStack(alignment: .leading) {
                    Text("High: \(Int(forecast.maxTemperature))°F")
                    Text("Low: \(Int(forecast.minTemperature))°F")
                }
                
                Spacer()
                
                VStack(alignment: .trailing) {
                    Text("Precipitation: \(Int(forecast.precipitationProbability * 100))%")
                    Text("Wind: \(Int(forecast.windSpeed)) mph")
                }
            }
            .font(.subheadline)
            
            if forecast.stormRisk > 0.5 {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text("Storm Risk: High")
                        .fontWeight(.medium)
                }
                .font(.subheadline)
                .padding(.vertical, 4)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(radius: 2)
    }
}

struct ForecastDetailView: View {
    let forecastData: [DailyForecast]
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            List(forecastData.indices, id: \.self) { index in
                ForecastDetailCard(forecast: forecastData[index])
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            .navigationTitle("14-Day Forecast")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

class WeatherOverlay: NSObject, MKOverlay {
    let coordinate: CLLocationCoordinate2D
    let intensity: Double
    
    var boundingMapRect: MKMapRect {
        let point = MKMapPoint(coordinate)
        let size = MKMapSize(width: 1000, height: 1000)
        return MKMapRect(origin: point, size: size)
    }
    
    init(coordinate: CLLocationCoordinate2D, intensity: Double) {
        self.coordinate = coordinate
        self.intensity = intensity
    }
}

class WeatherOverlayRenderer: MKOverlayRenderer {
    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard let overlay = overlay as? WeatherOverlay else { return }
        
        let rect = self.rect(for: overlay.boundingMapRect)
        
        let color = UIColor.blue.withAlphaComponent(CGFloat(overlay.intensity / 10.0))
        context.setFillColor(color.cgColor)
        context.fillEllipse(in: rect)
    }
}

#Preview {
    RadarView()
        .environmentObject(WeatherService())
        .environmentObject(LocationManager())
}