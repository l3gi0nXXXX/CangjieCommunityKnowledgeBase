# CJ-HUMANEVAL-099: closest_integer

- Source task: `HumanEval/99`
- Cangjie signature: `public func closest_integer(value: String): Int64`
- Test calls expanded from official HumanEval plus public contract boundaries: `6`

## Model-Facing Task

Implement the function in `starter/src/solution.cj` according to the source task. Keep the public Cangjie signature unchanged.

## Static-Language Contract

The source oracle first converts `value` to a Python `float`. To preserve that decimal-text-to-binary64 conversion for long inputs, the Cangjie translation must use `Decimal.parse(value).toFloat64()` as the input adapter and then round that binary64 value to the nearest integer, breaking exact half ties away from zero. `Decimal` is not the final exact rounding domain: after `toFloat64()`, truncation, fractional comparison, and tie handling must all use the converted binary64 value. Manually accumulating decimal digits or rounding directly in the Decimal domain is not equivalent to the source contract near binary64 precision boundaries.

## Line-by-Line Prompt Translation

| Source line | HumanEval Python prompt | CangjieEval translation |
|---:|---|---|
| 1 | `` | `` |
| 2 | `def closest_integer(value):` | `public func closest_integer(value: String): Int64 {` |
| 3 | `    '''` | `// '''` |
| 4 | `    Create a function that takes a value (string) representing a number` | `// Create a function that takes a value (string) representing a number` |
| 5 | `    and returns the closest integer to it. If the number is equidistant` | `// and returns the closest integer to it. If the number is equidistant` |
| 6 | `    from two integers, round it away from zero.` | `// from two integers, round it away from zero.` |
| 7 | `` | `` |
| 8 | `    Examples` | `// Examples` |
| 9 | `    >>> closest_integer("10")` | `// Example: closest_integer("10")` |
| 10 | `    10` | `// 10` |
| 11 | `    >>> closest_integer("15.3")` | `// Example: closest_integer("15.3")` |
| 12 | `    15` | `// 15` |
| 13 | `` | `` |
| 14 | `    Note:` | `// Note:` |
| 15 | `    Rounding away from zero means that if the given number is equidistant` | `// Rounding away from zero means that if the given number is equidistant` |
| 16 | `    from two integers, the one you should return is the one that is the` | `// from two integers, the one you should return is the one that is the` |
| 17 | `    farthest from zero. For example closest_integer("14.5") should` | `// farthest from zero. For example closest_integer("14.5") should` |
| 18 | `    return 15 and closest_integer("-14.5") should return -15.` | `// return 15 and closest_integer("-14.5") should return -15.` |
| 19 | `    '''` | `// '''` |
