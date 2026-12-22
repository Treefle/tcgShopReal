# Store Management System Implementation

## Overview
The store now has a complete day/night cycle system with an open/closed state, digital clock, customer spawning controls, and daily sales tracking with a review screen.

## Features

### 1. **Store Open/Closed State**
- The store starts CLOSED each day at 6:00 AM by default
- Press **O** to toggle between OPEN and CLOSED states
- Status is displayed in the top-left UI as "Status: OPEN/CLOSED"
  - Green text when OPEN
  - Red text when CLOSED
- Customers only spawn when the store is OPEN

### 2. **Digital Clock**
- A digital clock displays in the top-left corner showing "Time: HH:MM"
- Time advances automatically based on the game speed
- Time runs whether the store is open or closed
- Time is configurable via the GameStateManager (see Configuration below)

### 3. **Customer Spawning Logic**
- Customers ONLY spawn when:
  1. The store is OPEN
  2. The current time is before 6:00 PM (18:00)
- At 6:00 PM, the store automatically closes
- Once the store is closed AND all customers have left, the daily review appears

### 4. **Daily Sales Tracking**
- Every card sold is tracked with:
  - Card ID
  - Quantity sold
  - Total revenue
- Sales are recorded automatically when customers check out

### 5. **Daily Review Screen**
After all customers leave post-closing, a daily review screen appears showing:
- **Day Number** (e.g., "DAY 1 COMPLETE")
- **Total Revenue** generated that day
- **Cards Sold** breakdown sorted by quantity (most sold first)
  - Shows card name and quantity for each card type
- Press **any key** to continue to the next day

### 6. **Day Cycle**
Each new day:
1. Store resets to CLOSED state
2. Clock resets to 6:00 AM
3. Sales data clears (ready for next day tracking)
4. Day number increments
5. You can restock before opening the store

## Configuration

### Time Speed
Edit `GameStateManager.gd` to change the time multiplier:
```gdscript
@export var game_minutes_per_real_second := 1.0  # 1 game minute per real second
```
- Set to 2.0 for 2x speed
- Set to 0.5 for slower time

### Store Hours
Edit `GameStateManager.gd` to change when customers stop spawning:
```gdscript
@export var store_open_hour := 9       # 9 AM (not used yet, for reference)
@export var store_close_hour := 18     # 6 PM (18:00) - when customers stop spawning
@export var starting_hour := 6         # Start at 6 AM each day
```

## Input Controls

| Key | Action | Effect |
|-----|--------|--------|
| **O** | `toggle_store` | Opens/closes the store |
| **F10** | `end_day` (optional) | Manually trigger end of day for testing |
| **B** | Build Mode | Toggle building mode (existing) |
| **Left Click** | Scan Card | Scan a card (existing) |
| **Right Click** | Checkout | Checkout with card (existing) |

## Technical Details

### Scripts Added
1. **GameStateManager.gd** (Autoload)
   - Handles all time management
   - Tracks daily sales statistics
   - Manages store open/closed state
   - Emits signals for UI updates

2. **DailyReportUI.gd**
   - Manages the daily review screen UI
   - Pauses the game when active
   - Displays sales breakdown

3. **Updated card_shop_3d.gd**
   - Integrates all systems together
   - Updates UI displays
   - Manages customer spawning based on time/store state
   - Records sales data

### Scenes Added/Modified
1. **daily_report_ui.tscn** (New)
   - Daily review screen UI with formatted layout

2. **card_shop_3d.tscn** (Modified)
   - Added ClockLabel for time display
   - Added StoreStatusLabel for open/closed status

### Signals
The GameStateManager emits these signals:
- `store_opened` - When store opens
- `store_closed` - When store closes
- `day_started` - When a new day begins
- `day_ended` - When a day completes
- `time_updated(time_string)` - Every minute update
- `time_changed(hour, minute)` - Every minute update (detailed)

## Workflow Example

1. **Start game** - Store is CLOSED at 6:00 AM
2. **Restock shelves** - Use build mode to arrange inventory
3. **Press O** - Open the store (9:00 AM is a good time)
4. **Customers arrive** - They'll start spawning and shopping
5. **6:00 PM** - Clock hits 6 PM, store automatically closes, customers continue leaving
6. **Wait** - Once all customers leave, daily review appears
7. **Review** - See sales breakdown, press any key
8. **Next day** - New day starts at 6 AM, closed again
9. **Repeat** - Restock and open again

## Future Enhancements

Possible improvements:
- Adjustable store opening/closing times (user selectable per day)
- More detailed analytics (peak hours, best/worst sellers)
- Restocking UI to buy new cards
- Customer behavior variations (buying more at certain times)
- Weekend/weekday variations
- Season/special event tracking
