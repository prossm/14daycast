# Weather Radar iOS App

A SwiftUI iOS application that displays a 14-day weather forecast with radar visualization using Google Earth Engine's WeatherNext 2 dataset. The app provides storm alerts and notifications based on the user's location.

## Features

- **Interactive Radar Map**: Satellite view with weather overlay showing precipitation intensity
- **14-Day Forecast**: Detailed daily forecasts with temperature, precipitation, and wind data
- **Storm Detection**: Automated detection of severe weather patterns
- **Push Notifications**: Alerts for incoming storms based on user location
- **Location Services**: Automatic location detection and manual location entry options
- **Real-time Updates**: Weather data refreshed based on current conditions

## Data Source

This app uses the **WeatherNext 2** dataset from Google Earth Engine:
- **Dataset ID**: `projects/gcp-public-data-weathernext/assets/weathernext_2_0_0`
- **Coverage**: Global (90°S to 90°N, 180°W to 180°E)
- **Resolution**: 0.25 degrees spatial, 6-hour temporal
- **Forecast Length**: Up to 15 days
- **Variables**: Precipitation, temperature, wind, humidity, and more

## Setup Instructions

### 1. Prerequisites

- **Xcode 15.0+**
- **iOS 17.0+** target deployment
- **Google Earth Engine API Access**

### 2. Google Earth Engine Setup

1. **Request Access**: Fill out the [WeatherNext Data Request Form](https://docs.google.com/forms/d/e/1FAIpQLSeCf1JY8G78UDWzbm0ly9kJxfSjUIJT5WyMR_HiNqCm-IHIBg/viewform)

2. **Create Google Cloud Project**:
   - Go to [Google Cloud Console](https://console.cloud.google.com/)
   - Create a new project or select existing one
   - Enable the Earth Engine API

3. **Generate API Key**:
   - Navigate to APIs & Services > Credentials
   - Create new API Key
   - Restrict key to Earth Engine API for security

4. **Configure App**:
   - Open `WeatherRadar/Config.plist`
   - Replace `YOUR_API_KEY_HERE` with your actual API key

### 3. Installation

1. **Clone/Download** the project to your local machine
2. **Open** `WeatherRadar.xcodeproj` in Xcode
3. **Configure** your API key in `Config.plist`
4. **Build and Run** the project on device or simulator

### 4. Permissions

The app requests the following permissions:
- **Location Services**: Optional - for automatic location detection
- **Notifications**: For storm alerts

**Location Privacy Options:**
- **Automatic Location**: Uses device GPS for current location (requires location permission)
- **Manual Location**: Search and select any location without sharing device location
- Users can switch between modes or change locations at any time

These permissions are requested on first launch, and manual location entry is always available as an alternative.

## Project Structure

```
WeatherRadar/
├── WeatherRadarApp.swift          # App entry point
├── ContentView.swift              # Main view controller
├── Config.plist                   # API configuration
├── Views/
│   ├── RadarView.swift            # Radar map and forecast UI
│   └── LocationViews.swift        # Manual location search and settings
├── Services/
│   └── WeatherService.swift       # Weather data fetching and processing
├── Managers/
│   ├── LocationManager.swift      # Location services
│   └── NotificationManager.swift  # Push notifications
└── Assets.xcassets               # App icons and assets
```

## Key Components

### LocationManager
- Handles location permission requests
- Supports both automatic GPS and manual location entry
- Stores user location persistently with display names
- Manages location updates and geocoding services

### WeatherService
- Fetches data from WeatherNext 2 API
- Processes weather data and generates forecasts
- Detects storm patterns and calculates risk levels
- Provides fallback mock data when API unavailable

### NotificationManager
- Schedules storm alert notifications
- Handles immediate severe weather alerts
- Manages notification permissions and delivery

### RadarView
- Displays interactive map with weather overlay
- Shows 14-day forecast timeline
- Provides detailed forecast information
- Includes location settings and change location options

### LocationViews
- Manual location search with geocoding
- Location settings management
- Search results with detailed location information
- Seamless switching between automatic and manual modes

## Storm Detection Algorithm

The app implements a multi-factor storm detection system:

1. **Risk Calculation**: Based on precipitation intensity, wind speed, and temperature
2. **Severity Levels**: Light (50-60%), Moderate (60-80%), Severe (80%+)
3. **Alert Timing**: Notifications sent 6 hours before predicted storms
4. **Affected Radius**: Calculated based on storm intensity (25-50km range)

## API Integration

### WeatherNext 2 Access
- Uses Google Earth Engine REST API
- Authenticates with API key
- Requests specific geographical regions
- Handles rate limiting and error responses

### Data Processing
- Converts raw weather data to forecast objects
- Calculates derived metrics (storm risk, affected areas)
- Implements caching for offline functionality

## Error Handling

- **Network Failures**: Falls back to mock data
- **API Errors**: Displays user-friendly error messages  
- **Location Errors**: Prompts user to enable location services
- **Permission Denied**: Provides settings guidance

## Future Enhancements

- [ ] Offline map caching
- [ ] Historical weather data
- [ ] Multiple location support
- [ ] Advanced storm tracking
- [ ] Weather widgets
- [ ] Apple Watch companion app

## Troubleshooting

### Common Issues

1. **No Weather Data Loading**
   - Verify API key is correctly set in `Config.plist`
   - Check internet connectivity
   - Ensure WeatherNext 2 access has been granted

2. **Location Not Working**
   - Use manual location entry as an alternative
   - Enable location services in iOS Settings if using automatic location
   - Grant permission when prompted for GPS access
   - Check location services are enabled for the app in Settings

3. **No Notifications**
   - Enable notifications in iOS Settings
   - Check notification permissions in app settings
   - Verify storm detection is working

### Debug Mode

The app includes fallback mock data that activates when:
- API key is invalid or missing
- Network connection fails
- WeatherNext 2 service is unavailable

## License

This project is for educational and research purposes. WeatherNext 2 data usage must comply with Google's terms of service and the dataset's specific usage requirements.

## Support

For technical issues:
1. Check the troubleshooting section
2. Verify all setup steps are completed
3. Ensure iOS version compatibility

For WeatherNext 2 dataset access issues, contact Google Earth Engine support.