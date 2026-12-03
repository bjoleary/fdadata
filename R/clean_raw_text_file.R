#' Reads in a file and remove headers, quotes, and null characters
#'
#' FDA's bulk text files carry no encoding label. They are Windows-1252, not
#' Latin-1: the two agree on letters such as "é" (byte E9), but "™" is byte 99,
#' which exists only in Windows-1252 (1,482 times in pmn96cur.txt, 2026-12).
#' Decode them as Windows-1252 and keep the result in UTF-8. Converting to
#' ASCII instead turned every non-ASCII byte into a SUB control character
#' (0x1A), so "bioMérieux" became "bioM\\032rieux".
#'
#' @param filepath The path of the file to clean
#' @return A clean UTF-8 string with no headers, quotes, or null characters
#' @export
#'
clean_raw_text_file <- function(filepath) {
  message("Cleaning string from ", filepath, sep = "")
  cleaner_string <- readLines(filepath, skipNul = TRUE)
  cleaner_string <-
    stringi::stri_encode(cleaner_string, from = "windows-1252", to = "UTF-8")
  cleaner_string <- gsub("\"", "", cleaner_string[-1])
  # Remove null character
  cleaner_string <- gsub("\\0", "", cleaner_string)
  # Remove carriage return, keep line feed
  cleaner_string <-
    stringr::str_remove_all(
      string = cleaner_string,
      pattern =
        stringr::fixed(
          pattern = "^M",
          ignore_case = TRUE
        )
    )
}
