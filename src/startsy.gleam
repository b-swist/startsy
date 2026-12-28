import gleam/int
import gleam/list
import gleam/option.{None, Some}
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
  let app = lustre.application(init, update, view)
  let assert Ok(_) = lustre.start(app, "#app", Nil)

  Nil
}

type Model {
  Model(timezone: duration.Duration, time: timestamp.Timestamp, notes: String)
}

type Message {
  ClockTicked
  UserSubmittedQuery(List(#(String, String)))
  LocalStorageReturnedNotes(Result(String, Nil))
  UserUpdatedNotes(String)
}

fn init(_) -> #(Model, Effect(Message)) {
  let timezone = calendar.local_offset()
  let time = timestamp.system_time()
  let notes = ""
  let effects = effect.batch([tick(), get_notes()])

  #(Model(timezone:, time:, notes:), effects)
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
        Ok(query) if query != "" -> #(model, redirect(query))
        _ -> #(model, effect.none())
      }
    }
    LocalStorageReturnedNotes(Error(_)) -> #(model, effect.none())
    LocalStorageReturnedNotes(Ok(notes)) -> #(
      Model(..model, notes:),
      effect.none(),
    )
    UserUpdatedNotes(notes) -> #(Model(..model, notes:), save_notes(notes))
  }
}

fn create_url(format: String, query: String) -> String {
  let encoded = uri.percent_encode(query)
  string.replace(format, each: "%s", with: encoded)
}

fn redirect(query: String) -> Effect(Message) {
  use _ <- effect.from
  let url = create_url("https://duckduckgo.com/?q=%s", query)
  location_assign(url)
}

@external(javascript, "./startsy.ffi.mjs", "location_assign")
fn location_assign(_url: String) -> Nil {
  Nil
}

fn view(model: Model) -> Element(Message) {
  html.main([], [
    time(model),
    searchbar(),
    links(),
    html.div([attribute.class("extra")], [
      calendar(model),
      notes(model),
    ]),
  ])
}

fn time(model: Model) -> Element(Message) {
  let #(date, time) = timestamp.to_calendar(model.time, model.timezone)
  let hour = pad_with_zeros(time.hours, to: 2)
  let minutes = pad_with_zeros(time.minutes, to: 2)
  let day = pad_with_zeros(date.day, to: 2)

  let weekday = date |> calendar.day_of_week() |> day_of_week_to_short_string()
  let month = month_to_short_string(date.month)

  html.div([], [
    html.time([attribute.class("clock")], [html.text(hour <> ":" <> minutes)]),
    html.time([attribute.class("date")], [
      html.text(weekday <> " " <> day <> " " <> month),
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

fn links() -> Element(Message) {
  let categories = [
    #("general", [
      #("protonmail", "https://mail.proton.me/"),
      #("teams", "https://teams.cloud.microsoft/"),
      #("youtube", "https://www.youtube.com/"),
    ]),
    #("dev", [
      #("github", "https://github.com/"),
      #("codeberg", "https://codeberg.org/"),
      #("archwiki", "https://wiki.archlinux.org/")
    ]),
    #("other", [
      #("desmos", "https://www.desmos.com/calculator"),
      #("wikipedia", "https://en.wikipedia.org/"),
      #("fmhy", "https://fmhy.net/"),
    ]),
  ]

  html.nav(
    [attribute.class("links")],
    list.map(categories, fn(category) {
      let #(header, links) = category

      html.section([], [
        html.header([attribute.class("section-header")], [
          html.text(header),
        ]),

        html.ul(
          [],
          list.map(links, fn(link) {
            let #(title, ref) = link
            html.li([], [html.a([attribute.href(ref)], [html.text(title)])])
          }),
        ),
      ])
    }),
  )
}

fn notes(model: Model) -> Element(Message) {
  html.section([], [
    html.header([attribute.class("section-header")], [
      html.text("notes"),
    ]),
    html.textarea(
      [attribute.value(model.notes), event.on_input(UserUpdatedNotes)],
      model.notes,
    ),
  ])
}

fn get_notes() -> Effect(Message) {
  use dispatch <- effect.from

  get_localstorage("notes")
  |> LocalStorageReturnedNotes
  |> dispatch
}

fn save_notes(notes: String) -> Effect(Message) {
  use _ <- effect.from
  set_localstorage("notes", notes)
}

@external(javascript, "./startsy.ffi.mjs", "get_localstorage")
fn get_localstorage(_key: String) -> Result(String, Nil) {
  Error(Nil)
}

@external(javascript, "./startsy.ffi.mjs", "set_localstorage")
fn set_localstorage(_key: String, _value: String) -> Nil {
  Nil
}

const days_of_week = [
  calendar.Monday,
  calendar.Tuesday,
  calendar.Wednesday,
  calendar.Thursday,
  calendar.Friday,
  calendar.Saturday,
  calendar.Sunday,
]

fn calendar(model: Model) -> Element(Message) {
  let #(today, _) = timestamp.to_calendar(model.time, model.timezone)
  let month = month_to_short_string(today.month)
  let year = int.to_string(today.year)

  html.section([], [
    html.header([attribute.class("section-header")], [
      html.text(month <> " " <> year),
    ]),

    html.table([attribute.class("calendar")], [
      html.thead([], [
        html.tr(
          [],
          list.map(days_of_week, fn(weekday) {
            html.th([], [html.text(day_of_week_to_calendar_string(weekday))])
          }),
        ),
      ]),

      html.tbody([], week_rows(today)),
    ]),
  ])
}

fn week_rows(today: calendar.Date) {
  let offset =
    calendar.Date(..today, day: 1)
    |> calendar.day_of_week()
    |> day_of_week_offset()

  let dates =
    int.range(from: days_in_month(today), to: 0, with: [], run: list.prepend)

  let cells =
    list.repeat(None, times: offset)
    |> list.append(list.map(dates, fn(x) { Some(x) }))

  list.sized_chunk(cells, into: 7)
  |> list.map(fn(week) {
    html.tr(
      [],
      list.map(week, fn(day) {
        case day {
          None -> html.td([], [])
          Some(n) ->
            html.td(
              case n == today.day {
                True -> [attribute.class("today")]
                False -> []
              },
              [int.to_string(n) |> html.text()],
            )
        }
      }),
    )
  })
}

fn days_in_month(date: calendar.Date) -> Int {
  case date.month {
    calendar.January
    | calendar.March
    | calendar.May
    | calendar.July
    | calendar.August
    | calendar.October
    | calendar.December -> 31

    calendar.April | calendar.June | calendar.September | calendar.November ->
      30

    calendar.February ->
      case calendar.is_leap_year(date.year) {
        True -> 29
        False -> 28
      }
  }
}

fn day_of_week_offset(day_of_week: calendar.DayOfWeek) -> Int {
  case day_of_week {
    calendar.Monday -> 0
    calendar.Tuesday -> 1
    calendar.Wednesday -> 2
    calendar.Thursday -> 3
    calendar.Friday -> 4
    calendar.Saturday -> 5
    calendar.Sunday -> 6
  }
}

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

fn day_of_week_to_calendar_string(day_of_week: calendar.DayOfWeek) -> String {
  case day_of_week {
    calendar.Monday -> "mo"
    calendar.Tuesday -> "tu"
    calendar.Wednesday -> "we"
    calendar.Thursday -> "th"
    calendar.Friday -> "fr"
    calendar.Saturday -> "sa"
    calendar.Sunday -> "su"
  }
}
