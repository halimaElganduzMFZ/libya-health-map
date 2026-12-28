# Libya Health Map

Libya Health Map is a personal Flutter project built to improve access to information about healthcare facilities and services in Misrata and across Libya. Visitors can browse service categories and narrow their search by location or specialty.

## My contribution

I developed the Flutter interface and built a separate PHP API and MySQL database to manage facility and service information. The mobile application uses the API to retrieve the information it displays.

## Screenshots

| Guest home | Service categories | Advanced search |
| --- | --- | --- |
| ![Guest home](screenshots/03-guest-home.png) | ![Service categories](screenshots/04-home-categories.png) | ![Advanced search](screenshots/06-advanced-search.png) |

| Facility directory | Search filters | Facility details |
| --- | --- | --- |
| ![Facility directory](screenshots/05-facilities.png) | ![Search filters](screenshots/07-search-filters.png) | ![Facility details](screenshots/10-facility-details.png) |

| Clinic calendar | Doctor profile | Booking form |
| --- | --- | --- |
| ![Clinic calendar](screenshots/11-clinic-calendar.png) | ![Doctor profile](screenshots/13-doctor-profile.png) | ![Booking form](screenshots/17-booking-form.png) |

The screenshots use sample data.


Electronic payments and bank-transfer integration with a financial provider remain future work.

[View my portfolio](https://www.halimaelganduz.ly/)

## Run the Android app

Install Flutter and the Android SDK, then run:

```sh
flutter pub get
flutter run --dart-define=API_BASE_URL=https://example.com/api
```

Replace the example URL with your authorized backend endpoint. This repository contains the mobile app. The PHP backend and database are deployed separately.
