# Voya

[![CI](https://github.com/LeonardoDaCostaAguiar/Voya/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/LeonardoDaCostaAguiar/Voya/actions/workflows/CI.yml)

Voya is an iOS autonomous ride app built with SwiftUI, following real Apple Maps routes from request to arrival. Dispatch, vehicle movement, and pricing are simulated locally on real MapKit routing and geocoding, with no backend.

## Features

- Request a car and follow its approach on a real route
- Two categories, Voya Comfort and Voya Aurora, with real fare calculation and discounts that never break the minimum fare
- Address autocomplete restricted to Brazil
- Live Activity and Dynamic Island with progress, percentage, and estimated arrival in every phase of the ride
- Emergency stop with a support car with blinking roof lights, tracked live until it reaches you
- Arrival alert 300 meters from the destination, with vibration and a notification reminding you to check your belongings
- Ride history
- English, Brazilian Portuguese, and Spanish
- Light and dark modes
- Dynamic Type and VoiceOver support

## Siri

Ask Siri for a car without opening the app, in English, Brazilian Portuguese, or Spanish:

> "Hey Siri, request a Voya Aurora"

Siri asks where you are going, sorts out places with the same name by voice, and reads back the category, destination, price, and estimated arrival before you confirm out loud. The price Siri speaks is the final price for that destination. While a voice request is in progress, the app shows a listening screen so nothing interferes with the order, and once confirmed the car is dispatched with its Live Activity on the Lock Screen.

## Requirements

- iOS 18.0 or later

## Architecture

The app follows the Model–View–ViewModel–Coordinator (MVVM-C) architecture, with coordinators owning navigation and services built behind protocols, so each layer can be tested in isolation.

## Testing

- Unit tests (XCTest)
- UI tests (XCUITest)
- 776 tests, run on every push by GitHub Actions

## Built With

- Swift
- SwiftUI
- MapKit
- SwiftData
- ActivityKit
- App Intents
- MVVM-C architecture
- XCTest and XCUITest
- GitHub Actions

No third-party dependencies.

## Author

Created by **Leonardo da Costa Aguiar**.
