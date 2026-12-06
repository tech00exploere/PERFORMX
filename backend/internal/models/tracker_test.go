package models

import "testing"

func TestTrackerEnumsAndWeekdays(t *testing.T) {
	if !TrackerTypeAttendance.IsValid() || !TrackerTypeHabit.IsValid() {
		t.Fatal("expected attendance and habit tracker types to be valid")
	}
	if TrackerType("invalid").IsValid() {
		t.Fatal("expected unknown tracker type to be invalid")
	}

	if !HabitUnitMinutes.IsValid() || !HabitUnitHours.IsValid() || !HabitUnitCount.IsValid() || !HabitUnitQuantity.IsValid() {
		t.Fatal("expected standard habit units to be valid")
	}
	if HabitUnit("liters").IsValid() {
		t.Fatal("expected unknown habit unit to be invalid")
	}

	if !StatusPending.IsValid() || !StatusPresent.IsValid() || !StatusLate.IsValid() || !StatusAbsent.IsValid() || !StatusExcused.IsValid() {
		t.Fatal("expected standard occurrence statuses to be valid")
	}
	if OccurrenceStatus("skipped").IsValid() {
		t.Fatal("expected unknown occurrence status to be invalid")
	}

	days, err := NormalizeWeekdays([]string{" MON ", "wed", "mon", "Fri"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(days) != 3 || days[0] != "mon" || days[1] != "wed" || days[2] != "fri" {
		t.Fatalf("unexpected normalized weekdays: %#v", days)
	}

	if _, err := NormalizeWeekdays(nil); err == nil {
		t.Fatal("expected error for empty weekdays")
	}
	if _, err := NormalizeWeekdays([]string{"mon", "funday"}); err == nil {
		t.Fatal("expected error for invalid weekday token")
	}
}
