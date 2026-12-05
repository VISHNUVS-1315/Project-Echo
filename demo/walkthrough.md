# Project Echo - Demo Walkthrough

## Overview
This document provides a reproducible walkthrough of the Project Echo MVP, demonstrating the core workflow from record import to querying.

## Demo Dataset
The following fictional records have been added to the Knowledge Library:

### Record 1: Meeting Decision - Q1 Planning
- **Type**: Meeting notes
- **Project**: Project Mercury
- **Date**: February 15, 2024
- **Content**: "During the Q1 planning meeting, the team decided to adopt the new ETL pipeline for processing sensor data. The decision was made after evaluating three alternative approaches and selecting the one with the best performance-to-cost ratio. Key stakeholders present: Alice (Lead), Bob (Architect), Carol (Product Owner)."

### Record 2: Technical Report - System Architecture
- **Type**: Technical report
- **Project**: Project Mercury
- **Date**: March 1, 2024
- **Content**: "The new ETL pipeline consists of three stages: extraction, transformation, and loading. The extraction phase pulls data from IoT sensors every 30 seconds. The transformation phase normalizes the data and removes outliers. The loading phase stores the processed data in the central database for analysis. Expected latency: less than 5 seconds from sensor reading to database entry."

### Record 3: Project Update - Q2 Goals
- **Type**: Project update
- **Project**: Project Mercury
- **Date**: March 15, 2024
- **Content**: "For Q2, the focus will be on expanding sensor coverage to 50 additional nodes and implementing the machine learning classification model for anomaly detection. The team will also conduct user acceptance testing with the operations team."

## Core Flow Walkthrough

### 1. Adding Records
**Step 1**: Navigate to the "Knowledge Library" screen
**Step 2**: Tap the FAB ( Floating Action Button ) to add a new record
**Step 3**: Fill in the form:
   - Title: "Meeting Decision - Q1 Planning"
   - Content: The meeting minutes as shown above
   - Project: "Project Mercury"
   - Tap "Save"
**Step 4**: The record appears in the library list with the project tag
**Step 5**: Repeat for the other two records (Technical Report and Project Update)

### 2. Project Memory Timeline
**Step 1**: Navigate to the "Project Memory" screen
**Step 2**: The timeline should display three entries, one for each record added
**Step 3**: Each entry shows the title, date, and type (update)
**Step 4**: New records added via the Knowledge Library automatically appear in the timeline

### 3. Ask Echo - Question Answering
**Step 1**: Navigate to the "Ask Echo" screen
**Step 2**: Ensure "All Projects" is selected or select "Project Mercury"
**Step 2**: Enter a question: "Why was the ETL pipeline adopted?"
**Step 3**: Tap the send button
**Step 4**: Echo should answer based on the records, referencing the Meeting Decision record
**Step 5**: The answer includes clickable references that open the original supporting passage

### 4. Follow-up Questions
**Step 1**: After receiving the answer, enter a follow-up: "What happened after that?"
**Step 2**: Echo should use the conversation context to answer, referencing the Project Update record about Q2 goals
**Step 3**: The answer should show how the decision led to subsequent actions

### 5. Cross-Source Retrieval
**Step 1**: Enter a question that spans multiple sources: "What is the system latency?"
**Step 2**: Echo should retrieve relevant passages from the Technical Report record
**Step 3**: The answer should include the latency information from the report

### 6. Insufficient Evidence
**Step 1**: Enter a question with no supporting evidence: "What was the weather on March 1, 2024?"
**Step 3**: Echo should state that insufficient evidence is found in the records

## Expected Evidence for Each Question

| Question | Expected Evidence | Record Source |
|---|---|---|
| "Why was the ETL pipeline adopted?" | Decision to adopt new pipeline | Meeting Decision record |
| "What is the system latency?" | Less than 5 seconds from sensor to database | Technical Report record |
| "What are the Q2 goals?" | Expand sensor coverage, implement ML model | Project Update record |
| "What happened after the decision?" | Q2 goals and expanded coverage | Project Update record |
| "What was the weather on [date]?" | Insufficient evidence | No records contain weather data |

## Backend Configuration
The app connects to the backend at `http://10.0.2.2:8000` for Android Emulator, or `http://10.0.2.2:8000` with `adb reverse` for USB phones. For USB-connected phones, ensure `adb reverse tcp:8000 tcp:8000` is run before launching the app.

## Build Commands
- **Build APK**: `flutter build apk --debug --dart-define BASE_URL=http://10.0.2.2:8000`
- **Run on Emulator**: `flutter run -d emulator-5554`
- **Run on Web**: `flutter run -d chrome --dart-define BASE_URL=https://your-domain.com`