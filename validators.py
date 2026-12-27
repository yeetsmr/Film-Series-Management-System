# form validation for add / edit title
# returns {field: message}, empty dict = valid
from datetime import date, datetime

TYPES = ("Movie", "TV Show")

RATINGS = (
    "TV-MA", "TV-14", "TV-PG", "R", "PG-13", "TV-Y7", "TV-Y", "PG",
    "TV-G", "NR", "G", "TV-Y7-FV", "NC-17", "UR",
)

MIN_YEAR = 1900
NAME_MAX_LEN = 255
DESCRIPTION_MAX_LEN = 1000


def _get(form, key):
    value = form.get(key)
    if value is None:
        return ""
    return str(value).strip()


def _to_int(text):
    try:
        return int(text)
    except (TypeError, ValueError):
        return None


def parse_list(text):
    # "a, b, c" -> ["a", "b", "c"]
    if not text:
        return []
    seen, result = set(), []
    for part in str(text).split(","):
        item = part.strip()
        if item and item.lower() not in seen:
            seen.add(item.lower())
            result.append(item)
    return result


def validate_title(form):
    errors = {}
    this_year = date.today().year

    name = _get(form, "name")
    if not name:
        errors["name"] = "Title is required."
    elif len(name) > NAME_MAX_LEN:
        errors["name"] = f"Title must be at most {NAME_MAX_LEN} characters."

    type_ = _get(form, "type")
    if type_ not in TYPES:
        errors["type"] = "Type must be Movie or TV Show."

    # release year
    release_year = None
    year_text = _get(form, "release_year")
    if not year_text:
        errors["release_year"] = "Release year is required."
    else:
        release_year = _to_int(year_text)
        if release_year is None:
            errors["release_year"] = "Release year must be a whole number."
        elif not MIN_YEAR <= release_year <= this_year:
            errors["release_year"] = f"Release year must be between {MIN_YEAR} and {this_year}."
            release_year = None

    # date added (optional)
    added_text = _get(form, "date_added")
    if added_text:
        try:
            added = datetime.strptime(added_text, "%Y-%m-%d").date()
        except ValueError:
            errors["date_added"] = "Date added must be a valid date (YYYY-MM-DD)."
        else:
            if release_year is not None and added.year < release_year:
                errors["date_added"] = (
                    f"Date added cannot be earlier than the release year ({release_year})."
                )

    # movie -> duration, tv show -> seasons
    if type_ == "Movie":
        duration_text = _get(form, "duration_min")
        duration = _to_int(duration_text)
        if not duration_text:
            errors["duration_min"] = "Duration is required for a movie."
        elif duration is None or duration <= 0:
            errors["duration_min"] = "Duration must be a whole number greater than 0."
    elif type_ == "TV Show":
        seasons_text = _get(form, "season_count")
        seasons = _to_int(seasons_text)
        if not seasons_text:
            errors["season_count"] = "Number of seasons is required for a TV show."
        elif seasons is None or seasons < 1:
            errors["season_count"] = "Number of seasons must be at least 1."

    rating = _get(form, "rating")
    if rating not in RATINGS:
        errors["rating"] = "Please choose a rating from the list."

    if len(_get(form, "description")) > DESCRIPTION_MAX_LEN:
        errors["description"] = f"Description must be at most {DESCRIPTION_MAX_LEN} characters."

    return errors
