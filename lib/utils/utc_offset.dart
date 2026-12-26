/// The device's current time zone as the API's `utc_offset`: minutes east of
/// UTC. "Today" and daily counts then follow the user's calendar day.
int utcOffsetMinutes() => DateTime.now().timeZoneOffset.inMinutes;
