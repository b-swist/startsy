import { Ok, Error } from "./gleam.mjs";

export function set_timeout(delay, callback) {
  window.setTimeout(callback, delay);
}

export function location_assign(url) {
  window.location.replace(url);
}

export function get_localstorage(key) {
  const value = window.localStorage.getItem(key);
  return value === null ? new Error(undefined) : new Ok(value);
}

export function set_localstorage(key, value) {
  window.localStorage.setItem(key, value);
}
