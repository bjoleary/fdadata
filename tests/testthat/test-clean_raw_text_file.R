library(testthat)
# Can't test for null character removal because R doesn't let us use those
# at all.
#
test_that("Quote characters and first line get removed", {
  clean_string <- "Ugly string with quotes in it."
  ugly_string <- "\nUgly string with quotes \"in\" it."
  writeLines(ugly_string, "ugly_string_test_file.txt")
  expect_equal(
    clean_raw_text_file("ugly_string_test_file.txt"),
    clean_string
  )
  file.remove("ugly_string_test_file.txt")
})

test_that("Windows-1252 bytes decode to UTF-8 instead of SUB characters", {
  # FDA's files are Windows-1252: e-acute is byte E9 and the trademark sign is
  # byte 99, which Latin-1 does not have.
  path <- tempfile(fileext = ".txt")
  writeBin(
    c(
      charToRaw("KNUMBER|APPLICANT\n"),
      charToRaw("K260447|bioM"), as.raw(0xE9), charToRaw("rieux SA|VITEK"),
      as.raw(0x99), charToRaw("\n")
    ),
    path
  )
  cleaned <- clean_raw_text_file(path)
  expect_equal(cleaned, "K260447|bioMérieux SA|VITEK™")
  expect_false(grepl("\x1a", cleaned, fixed = TRUE))
  file.remove(path)
})
