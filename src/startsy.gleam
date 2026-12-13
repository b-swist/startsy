import gleam/int
import gleam/list
import gleam/string
import gleam/time/calendar
import gleam/time/duration
import gleam/time/timestamp
import gleam/uri
import lustre
import lustre/attribute
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/event

pub fn main() -> Nil {
  let timezone = calendar.local_offset()
  let now = timestamp.system_time()
  let model = Model(timezone, now)

  let app = lustre.application(init, update, view)
  let assert Ok(_) = lustre.start(app, "#app", model)

  Nil
}

type Model {
  Model(timezone: duration.Duration, time: timestamp.Timestamp)
}

type Message {
  ClockTicked
  UserSubmittedQuery(List(#(String, String)))
}

fn init(model: Model) -> #(Model, Effect(Message)) {
  #(model, tick())
}

fn tick() -> Effect(Message) {
  use dispatch <- effect.from
  use <- set_timeout(1000)

  dispatch(ClockTicked)
}

@external(javascript, "./startsy.ffi.mjs", "set_timeout")
fn set_timeout(_delay: Int, _callback: fn() -> a) -> Nil {
  Nil
}

fn update(model: Model, message: Message) -> #(Model, Effect(Message)) {
  case message {
    ClockTicked -> #(
      Model(..model, time: timestamp.add(model.time, duration.seconds(1))),
      tick(),
    )
    UserSubmittedQuery(fields) -> {
      case list.key_find(fields, "query") {
        Ok(query) -> {
          let url = create_url("https://duckduckgo.com/?q=%s", query)
          redirect(url)
          #(model, effect.none())
        }
        Error(_) -> #(model, effect.none())
      }
    }
  }
}

fn create_url(format: String, query: String) -> String {
  let encoded = uri.percent_encode(query)
  string.replace(format, each: "%s", with: encoded)
}

@external(javascript, "./startsy.ffi.mjs", "redirect")
fn redirect(_url: String) -> Nil {
  Nil
}

fn view(model: Model) -> Element(Message) {
  html.main([], [time(model), searchbar()])
}

fn time(model: Model) -> Element(Message) {
  let #(date, time) = timestamp.to_calendar(model.time, model.timezone)
  let hour = time.hours |> pad_with_zeros(to: 2)
  let minutes = time.minutes |> pad_with_zeros(to: 2)

  let day = date.day |> pad_with_zeros(to: 2)
  let weekday = date |> calendar.day_of_week() |> day_of_week_to_short_string()
  let month = date.month |> month_to_short_string()

  html.div([], [
    html.time([attribute.class("clock")], [html.text(hour <> ":" <> minutes)]),
    html.time([attribute.class("date")], [
      html.text(weekday <> ", " <> day <> " " <> month),
    ]),
  ])
}

fn pad_with_zeros(number: Int, to to: Int) -> String {
  int.to_string(number) |> string.pad_start(to:, with: "0")
}

fn searchbar() -> Element(Message) {
  html.div([attribute.class("searchbar")], [
    html.form([event.on_submit(UserSubmittedQuery)], [
      html.input([
        attribute.type_("search"),
        attribute.name("query"),
        attribute.placeholder("search..."),
        attribute.autocomplete("off"),
        attribute.autocapitalize("off"),
        attribute.spellcheck(False),
        attribute.autofocus(True),
      ]),
    ]),
  ])
}

// fn calendar(model: Model) -> Element(Message) {
//   todo
// }

fn month_to_short_string(month: calendar.Month) -> String {
  case month {
    calendar.January -> "jan"
    calendar.February -> "feb"
    calendar.March -> "mar"
    calendar.April -> "apr"
    calendar.May -> "may"
    calendar.June -> "jun"
    calendar.July -> "jul"
    calendar.August -> "aug"
    calendar.September -> "sep"
    calendar.October -> "oct"
    calendar.November -> "nov"
    calendar.December -> "dec"
  }
}

fn day_of_week_to_short_string(day_of_week: calendar.DayOfWeek) -> String {
  case day_of_week {
    calendar.Monday -> "mon"
    calendar.Tuesday -> "tue"
    calendar.Wednesday -> "wed"
    calendar.Thursday -> "thu"
    calendar.Friday -> "fri"
    calendar.Saturday -> "sat"
    calendar.Sunday -> "sun"
  }
}
