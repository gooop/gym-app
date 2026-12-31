import XCTest

/// The view code that the unit tests cannot call: the navigation, the time picker, the swipes and hold-to-exit.
@MainActor final class GymAppUITests: XCTestCase {
    private var app: XCUIApplication!

    /// The row of the saved workout in the list.
    private var row: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'New Workout'")).firstMatch
    }

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTest"] // an empty store in memory
        app.launch()
    }

    /// Launches on a list of workouts that fills the screen and more.
    private func launchSeeded() {
        app = XCUIApplication()
        app.launchArguments = ["-uiTest", "-seededList"]
        app.launch()
    }

    func testTimePickersSetTheTimeAndTheRestOfASavedWorkout() {
        app.buttons["New workout"].tap()
        type("2", into: "Sets (optional)")
        app.switches["Timed"].coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap() // the switch is at the right end of the row
        app.pickerWheels.element(boundBy: 0).adjust(toPickerWheelValue: "1 min")
        type("Plank\n", into: "Exercise")
        app.buttons["Add"].tap()
        XCTAssert(shows(app.staticTexts["Rest between sets?"]))
        app.pickerWheels.element(boundBy: 1).adjust(toPickerWheelValue: "15 sec")
        app.buttons["Add rest"].tap()
        XCTAssert(shows(app.staticTexts["1 min 30 sec · 2 sets · rest 1 min 15 sec"]))
        app.buttons["Save"].tap()
        XCTAssert(shows(row))
    }

    func testNewWorkoutStartsWithTheNameSelected() {
        app.buttons["New workout"].tap()
        XCTAssert(shows(app.keyboards.firstMatch))
        app.typeText("Legs") // no tap: the name has the focus, and the text replaces the selected name
        XCTAssertEqual(app.textFields["Workout Name"].value as? String, "Legs")
    }

    func testHoldToExitNeedsAHoldAndDiscardsTheWorkout() {
        app.buttons["New workout"].tap()
        XCTAssert(shows(app.keyboards.firstMatch))
        app.typeText("\n") // the name has the focus: the keyboard is over the buttons until return closes it
        let exit = app.buttons["Hold for half a second to discard workout"]
        XCTAssert(app.frame.contains(exit.frame)) // an empty list must not squeeze the buttons off the screen
        exit.tap()
        XCTAssert(app.buttons["Save"].exists) // a tap is not a hold
        exit.press(forDuration: 1)
        XCTAssert(shows(app.buttons["New workout"]))
        XCTAssertFalse(row.exists)
    }

    func testSwipeGoesToTheNextStepAndThenToTheEnd() {
        saveRepsWorkout()
        row.tap()
        XCTAssert(shows(app.staticTexts["Step 1 of 2"]))
        card(set: 1).swipeLeft()
        XCTAssert(shows(app.staticTexts["Step 2 of 2"]))
        app.buttons["Hold for half a second to exit workout"].press(forDuration: 1)
        XCTAssert(shows(row))

        row.tap()
        card(set: 1).swipeLeft()
        card(set: 2).swipeRight() // each direction goes to the next step
        XCTAssert(shows(app.staticTexts["Workout complete"]))
        XCTAssert(app.buttons["Back to workouts"].wait(for: \.isHittable, toEqual: true, timeout: 5)) // hidden until the burst
        // The button takes no touch while it comes up, and isHittable does not show that: tap until the list is back.
        for _ in 0 ..< 3 where !row.exists {
            app.buttons["Back to workouts"].tap()
            _ = row.waitForExistence(timeout: 2)
        }
        XCTAssert(row.exists)
    }

    func testListSwipeShowsEditAndDelete() {
        saveRepsWorkout()
        reveal("Edit").tap()
        XCTAssert(shows(app.staticTexts["5 reps · 2 sets"])) // the new-workout screen opens on that workout
        XCTAssertFalse(app.keyboards.firstMatch.exists) // an edit does not start on the name
        app.buttons["Save"].tap()
        XCTAssert(shows(row)) // its own name is not a duplicate
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'New Workout'")).count, 1) // overwritten, not copied
        reveal("Delete").tap()
        answer("Cancel")
        XCTAssert(row.exists) // Cancel keeps the workout
        reveal("Delete").tap()
        answer("Delete")
        XCTAssert(row.waitForNonExistence(timeout: 5))
    }

    func testSwipeDeletesAnExerciseInTheEditView() {
        saveRepsWorkout()
        reveal("Edit").tap() // the edit workout view opens on the workout
        let exercise = app.staticTexts["Squat"].firstMatch // the row of the added exercise
        XCTAssert(shows(exercise))
        let start = exercise.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: -100, dy: 0))) // swipeLeft() on the narrow name is too short to always open the row
        XCTAssert(shows(app.buttons["Delete"]))
        app.buttons["Delete"].tap()
        XCTAssert(exercise.waitForNonExistence(timeout: 5))
        XCTAssert(shows(app.staticTexts["NOTHING ADDED YET"]))
    }

    func testSelectInTheMoreMenuOpensSelectMode() {
        saveRepsWorkout()
        app.buttons["More"].tap()
        XCTAssert(shows(app.buttons["About"]))
        app.buttons["Select"].tap()
        XCTAssert(shows(app.buttons["Done"]))
        XCTAssertFalse(row.isSelected) // nothing is selected at the start
        XCTAssertFalse(app.buttons["Delete selected"].isEnabled)
        row.tap()
        XCTAssert(row.isSelected)
    }

    func testAboutInTheMoreMenuOpensAModalThatDismissCloses() {
        app.buttons["More"].tap()
        app.buttons["About"].tap()
        XCTAssert(shows(app.staticTexts["Thank you for downloading Gain Time!"]))
        XCTAssert(shows(app.buttons["Dismiss"]))
        app.buttons["Dismiss"].tap()
        XCTAssert(app.staticTexts["Thank you for downloading Gain Time!"].waitForNonExistence(timeout: 5))
    }

    func testSelectModeSelectsWorkoutsAndDeleteRemovesThem() {
        saveRepsWorkout()
        select()
        XCTAssertFalse(app.buttons["New workout"].exists) // the add button is now the check mark
        row.tap()
        XCTAssertFalse(row.isSelected) // a tap does not start the workout in select mode
        XCTAssertFalse(app.buttons["Delete selected"].isEnabled)
        XCTAssertLessThan(app.buttons["Delete selected"].frame.maxX, app.frame.midX) // bottom left, away from Done
        app.buttons["Done"].tap()
        XCTAssert(shows(app.buttons["New workout"]))
        XCTAssertFalse(app.buttons["Delete selected"].exists)

        select()
        app.buttons["Delete selected"].tap()
        XCTAssert(shows(app.staticTexts["This action cannot be undone"])) // the button expands
        XCTAssertFalse(app.alerts.firstMatch.exists) // no alert in select mode
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() // a tap outside closes it
        XCTAssert(shows(app.buttons["Delete selected"]))
        XCTAssert(row.isSelected) // the workout and select mode stay
        app.buttons["Delete selected"].tap()
        XCTAssert(shows(app.buttons["Delete"]))
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() // a tap on a workout only closes it
        XCTAssert(shows(app.buttons["Delete selected"]))
        XCTAssert(row.isSelected)
        app.buttons["Delete selected"].tap()
        app.buttons["Delete"].tap()
        XCTAssert(row.waitForNonExistence(timeout: 5))
        XCTAssert(shows(app.buttons["New workout"])) // the delete closes select mode
    }

    /// The add button floats over the list, at the bottom right: a long list must not push it out of the way.
    func testAddButtonSitsAtTheBottomRightAboveTheWorkouts() {
        launchSeeded() // the list is longer than the screen
        let bottom = app.frame.maxY
        let button = app.buttons["New workout"]
        XCTAssert(shows(button))
        XCTAssertGreaterThanOrEqual(button.frame.minY, bottom * 0.8) // the bottom of the screen, under the workouts
        XCTAssertLessThanOrEqual(button.frame.maxX, app.frame.maxX) // inside the screen
        XCTAssertGreaterThanOrEqual(button.frame.minX, app.frame.maxX - 80) // the right corner, not the left

        let last = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Workout 11'")).firstMatch
        XCTAssert(shows(last))
        XCTAssert(app.scrollViews.firstMatch.waitForExistence(timeout: 5))
        app.scrollViews.firstMatch.swipeUp(velocity: .fast) // to the end of the list
        app.scrollViews.firstMatch.swipeUp(velocity: .fast)
        XCTAssertLessThanOrEqual(last.frame.maxY, button.frame.minY) // the last workout can be seen in full, above the button
        XCTAssert(shows(app.buttons["More"]))

        button.tap() // and it still starts a new workout from there
        XCTAssert(shows(app.buttons["Save"]))
        XCTAssert(shows(app.keyboards.firstMatch))
    }

    func testSwipeDoesNotMoveAWorkoutInSelectMode() {
        saveRepsWorkout()
        select()
        let rest = row.frame
        var held = CGRect.zero
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { // press() keeps the main queue in operation
            held = self.row.frame
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = "mid-swipe"
            shot.lifetime = .keepAlways
            self.add(shot)
        }
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: row.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)), withVelocity: .slow, thenHoldForDuration: 4)
        XCTAssertEqual(held, rest) // the row stays under the finger
        XCTAssertFalse(app.buttons["Edit"].exists)
        XCTAssertFalse(app.buttons["Delete"].exists)
    }

    func testDragMovesAWorkoutInSelectMode() {
        launchSeeded()
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Workout 0'")).firstMatch
        let third = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Workout 2'")).firstMatch
        XCTAssert(shows(third))
        app.buttons["More"].tap()
        app.buttons["Select"].tap()
        XCTAssert(shows(app.buttons["Done"]))
        first.press(forDuration: 1, thenDragTo: third, withVelocity: .slow, thenHoldForDuration: 1)
        XCTAssertGreaterThan(first.frame.minY, app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Workout 1,'")).firstMatch.frame.minY)
        XCTAssertFalse(first.isSelected) // a drag is not a tap
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "reordered"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Saves "New Workout": 5 squats, 2 sets, no rest.
    private func saveRepsWorkout() {
        app.buttons["New workout"].tap()
        type("5", into: "Reps")
        type("2", into: "Sets (optional)")
        type("Squat\n", into: "Exercise") // last: only this keyboard has a return key to close it
        app.buttons["Add"].tap()
        app.buttons["No rest"].tap()
        app.buttons["Save"].tap()
        XCTAssert(shows(row))
    }

    /// Opens select mode from the "More" menu, and selects the workout.
    private func select() {
        app.buttons["More"].tap()
        app.buttons["Select"].tap()
        XCTAssert(shows(app.buttons["Done"]))
        row.tap()
        XCTAssert(row.isSelected)
    }

    private func type(_ text: String, into field: String) {
        app.textFields[field].tap()
        app.textFields[field].typeText(text)
    }

    /// Taps a button of the delete alert.
    private func answer(_ button: String) {
        XCTAssert(shows(app.alerts["Delete workout?"]))
        XCTAssert(app.alerts.staticTexts["This action cannot be undone"].exists)
        app.alerts.buttons[button].tap()
        XCTAssert(app.alerts.firstMatch.waitForNonExistence(timeout: 5))
    }

    private func shows(_ element: XCUIElement) -> Bool {
        element.waitForExistence(timeout: 5)
    }

    /// The stage card of the squat workout.
    private func card(set: Int) -> XCUIElement {
        let element = app.descendants(matching: .any)["Squat, Set \(set) of 2"]
        XCTAssert(shows(element))
        return element
    }

    /// Drags the row a short distance to the left (a full swipe does the first action), and returns the action button.
    private func reveal(_ action: String) -> XCUIElement {
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: row.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)))
        XCTAssert(shows(app.buttons[action]))
        return app.buttons[action]
    }
}
