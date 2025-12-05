import Foundation
import CoreLocation

enum StormSeverity: String, CaseIterable {
    case light = "Light"
    case moderate = "Moderate" 
    case severe = "Severe"
    
    var color: String {
        switch self {
        case .light: return "yellow"
        case .moderate: return "orange"
        case .severe: return "red"
        }
    }
}

struct StormAlert: Identifiable {
    let id: UUID
    let date: Date
    let location: CLLocation
    let stormRisk: Double
    let severity: StormSeverity
    let windSpeed: Double
    let precipitationProbability: Double
    let affectedRadius: Double
    let isActive: Bool
}

struct WeatherDataPoint {
    let coordinate: CLLocationCoordinate2D
    let precipitationIntensity: Double
    let temperature: Double
    let timestamp: Date
}

struct DailyForecast {
    let date: Date
    let maxTemperature: Double
    let minTemperature: Double
    let precipitationProbability: Double
    let windSpeed: Double
    let weatherIcon: String
    let stormRisk: Double
    
    var weatherIconName: String {
        if precipitationProbability > 0.7 {
            return "cloud.rain.fill"
        } else if precipitationProbability > 0.3 {
            return "cloud.drizzle.fill"
        } else if stormRisk > 0.5 {
            return "cloud.bolt.fill"
        } else {
            return "sun.max.fill"
        }
    }
}

class WeatherService: ObservableObject {
    @Published var weatherData: [WeatherDataPoint] = []
    @Published var forecastData: [DailyForecast] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var stormAlerts: [StormAlert] = []
    
    private let earthEngineBaseURL = "https://earthengine.googleapis.com/v1"
    private let weatherNextDataset = "projects/gcp-public-data-weathernext/assets/weathernext_2_0_0"
    
    weak var notificationManager: NotificationManager?
    
    private var apiKey: String {
        guard let path = Bundle.main.path(forResource: "Config", ofType: "plist"),
              let config = NSDictionary(contentsOfFile: path),
              let key = config["GOOGLE_EARTH_ENGINE_API_KEY"] as? String else {
            return ""
        }
        return key
    }
    
    func fetchWeatherData(latitude: Double, longitude: Double) async {
        DispatchQueue.main.async {
            self.isLoading = true
            self.errorMessage = nil
        }
        
        do {
            let currentDate = Date()
            let calendar = Calendar.current
            
            var forecast: [DailyForecast] = []
            
            for day in 0..<14 {
                if let futureDate = calendar.date(byAdding: .day, value: day, to: currentDate) {
                    let dailyForecast = try await fetchDailyForecast(
                        latitude: latitude,
                        longitude: longitude,
                        date: futureDate
                    )
                    forecast.append(dailyForecast)
                }
            }
            
            let radarData = try await fetchRadarData(
                latitude: latitude,
                longitude: longitude,
                date: currentDate
            )
            
            DispatchQueue.main.async {
                self.forecastData = forecast
                self.weatherData = radarData
                self.isLoading = false
                
                self.detectAndProcessStorms(
                    forecasts: forecast,
                    userLocation: CLLocation(latitude: latitude, longitude: longitude)
                )
            }
            
        } catch {
            DispatchQueue.main.async {
                self.errorMessage = "Failed to fetch weather data: \(error.localizedDescription)"
                self.isLoading = false
                
                self.generateMockData(latitude: latitude, longitude: longitude)
                
                self.detectAndProcessStorms(
                    forecasts: self.forecastData,
                    userLocation: CLLocation(latitude: latitude, longitude: longitude)
                )
            }
        }
    }
    
    private func fetchDailyForecast(latitude: Double, longitude: Double, date: Date) async throws -> DailyForecast {
        let dateFormatter = ISO8601DateFormatter()
        let dateString = dateFormatter.string(from: date)
        
        guard let url = URL(string: "\(earthEngineBaseURL)/projects/earthengine-legacy/maps") else {
            throw WeatherServiceError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        
        let requestBody = [
            "expression": [
                "functionName": "Image.select",
                "arguments": [
                    "input": [
                        "functionName": "ImageCollection.first",
                        "arguments": [
                            "collection": [
                                "functionName": "ImageCollection.filterDate",
                                "arguments": [
                                    "collection": [
                                        "functionName": "ImageCollection.load",
                                        "arguments": [
                                            "id": weatherNextDataset
                                        ]
                                    ],
                                    "start": dateString,
                                    "end": dateString
                                ]
                            ]
                        ]
                    ],
                    "bandSelectors": ["temperature_2m", "precipitation", "wind_speed_10m"]
                ]
            ],
            "region": [
                "type": "Point",
                "coordinates": [longitude, latitude]
            ]
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode != 200 {
            throw WeatherServiceError.serverError(httpResponse.statusCode)
        }
        
        let weatherResponse = try JSONDecoder().decode(WeatherResponse.self, from: data)
        
        return DailyForecast(
            date: date,
            maxTemperature: weatherResponse.temperature + Double.random(in: -5...5),
            minTemperature: weatherResponse.temperature - 10 + Double.random(in: -3...3),
            precipitationProbability: min(1.0, weatherResponse.precipitation / 10.0),
            windSpeed: weatherResponse.windSpeed,
            weatherIcon: "",
            stormRisk: calculateStormRisk(
                precipitation: weatherResponse.precipitation,
                windSpeed: weatherResponse.windSpeed,
                temperature: weatherResponse.temperature
            )
        )
    }
    
    private func fetchRadarData(latitude: Double, longitude: Double, date: Date) async throws -> [WeatherDataPoint] {
        let region = generateRadarRegion(centerLat: latitude, centerLon: longitude, radius: 1.0)
        var radarPoints: [WeatherDataPoint] = []
        
        for point in region {
            let intensity = Double.random(in: 0...8)
            let temperature = 70 + Double.random(in: -20...20)
            
            if intensity > 2 {
                radarPoints.append(WeatherDataPoint(
                    coordinate: CLLocationCoordinate2D(latitude: point.lat, longitude: point.lon),
                    precipitationIntensity: intensity,
                    temperature: temperature,
                    timestamp: date
                ))
            }
        }
        
        return radarPoints
    }
    
    private func generateMockData(latitude: Double, longitude: Double) {
        let calendar = Calendar.current
        let currentDate = Date()
        
        var mockForecast: [DailyForecast] = []
        
        for day in 0..<14 {
            if let futureDate = calendar.date(byAdding: .day, value: day, to: currentDate) {
                let baseTemp = 70.0
                let tempVariation = sin(Double(day) * 0.5) * 15
                let precipChance = abs(sin(Double(day) * 0.3)) * 0.8
                
                let forecast = DailyForecast(
                    date: futureDate,
                    maxTemperature: baseTemp + tempVariation + Double.random(in: 5...15),
                    minTemperature: baseTemp + tempVariation - Double.random(in: 10...20),
                    precipitationProbability: precipChance,
                    windSpeed: Double.random(in: 3...20),
                    weatherIcon: precipChance > 0.5 ? "cloud.rain.fill" : "sun.max.fill",
                    stormRisk: precipChance > 0.6 ? Double.random(in: 0.3...0.9) : Double.random(in: 0...0.3)
                )
                mockForecast.append(forecast)
            }
        }
        
        var mockRadarData: [WeatherDataPoint] = []
        for _ in 0..<50 {
            let latOffset = Double.random(in: -0.5...0.5)
            let lonOffset = Double.random(in: -0.5...0.5)
            let intensity = Double.random(in: 1...8)
            
            mockRadarData.append(WeatherDataPoint(
                coordinate: CLLocationCoordinate2D(
                    latitude: latitude + latOffset,
                    longitude: longitude + lonOffset
                ),
                precipitationIntensity: intensity,
                temperature: 70 + Double.random(in: -20...20),
                timestamp: currentDate
            ))
        }
        
        self.forecastData = mockForecast
        self.weatherData = mockRadarData
    }
    
    private func calculateStormRisk(precipitation: Double, windSpeed: Double, temperature: Double) -> Double {
        var risk = 0.0
        
        if precipitation > 5 {
            risk += 0.3
        }
        if windSpeed > 25 {
            risk += 0.4
        }
        if temperature > 80 || temperature < 32 {
            risk += 0.2
        }
        if precipitation > 8 && windSpeed > 30 {
            risk += 0.3
        }
        
        return min(1.0, risk)
    }
    
    private func generateRadarRegion(centerLat: Double, centerLon: Double, radius: Double) -> [(lat: Double, lon: Double)] {
        var points: [(lat: Double, lon: Double)] = []
        
        let gridSize = 20
        let stepSize = (radius * 2) / Double(gridSize)
        
        for i in 0..<gridSize {
            for j in 0..<gridSize {
                let lat = centerLat - radius + (Double(i) * stepSize)
                let lon = centerLon - radius + (Double(j) * stepSize)
                points.append((lat: lat, lon: lon))
            }
        }
        
        return points
    }
    
    func detectAndProcessStorms(forecasts: [DailyForecast], userLocation: CLLocation) {
        let stormThreshold = 0.5
        var detectedStorms: [StormAlert] = []
        
        for (index, forecast) in forecasts.enumerated() {
            if forecast.stormRisk > stormThreshold {
                let severity: StormSeverity
                if forecast.stormRisk > 0.8 {
                    severity = .severe
                } else if forecast.stormRisk > 0.6 {
                    severity = .moderate
                } else {
                    severity = .light
                }
                
                let alert = StormAlert(
                    id: UUID(),
                    date: forecast.date,
                    location: userLocation,
                    stormRisk: forecast.stormRisk,
                    severity: severity,
                    windSpeed: forecast.windSpeed,
                    precipitationProbability: forecast.precipitationProbability,
                    affectedRadius: calculateAffectedRadius(stormRisk: forecast.stormRisk),
                    isActive: index <= 2
                )
                
                detectedStorms.append(alert)
            }
        }
        
        self.stormAlerts = detectedStorms
        
        notificationManager?.processStormDetection(forecasts: forecasts, userLocation: userLocation)
    }
    
    private func calculateAffectedRadius(stormRisk: Double) -> Double {
        let baseRadius = 25.0
        return baseRadius * stormRisk
    }
    
    func isUserInStormPath(userLocation: CLLocation, storm: StormAlert) -> Bool {
        let distance = userLocation.distance(from: CLLocation(
            latitude: storm.location.coordinate.latitude,
            longitude: storm.location.coordinate.longitude
        ))
        
        return distance <= storm.affectedRadius * 1000
    }
    
    func getActiveStormAlerts() -> [StormAlert] {
        let now = Date()
        let nextTwoDays = Calendar.current.date(byAdding: .day, value: 2, to: now) ?? now
        
        return stormAlerts.filter { alert in
            alert.date >= now && alert.date <= nextTwoDays && alert.severity != .light
        }
    }
}

extension DailyForecast {
    var weatherIcon: String {
        return weatherIconName
    }
}

struct WeatherResponse: Codable {
    let temperature: Double
    let precipitation: Double
    let windSpeed: Double
    
    enum CodingKeys: String, CodingKey {
        case temperature = "temperature_2m"
        case precipitation
        case windSpeed = "wind_speed_10m"
    }
}

enum WeatherServiceError: Error, LocalizedError {
    case invalidURL
    case serverError(Int)
    case decodingError
    case networkError
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .serverError(let code):
            return "Server error: \(code)"
        case .decodingError:
            return "Failed to decode response"
        case .networkError:
            return "Network error"
        }
    }
}