//! Shared wire-safe domain types for API payloads.

use serde::{Deserialize, Deserializer, Serialize};
use thiserror::Error;

/// Maximum integer value representable without precision loss in IEEE-754 double (`2^53 - 1`).
pub(crate) const MAX_SAFE_INT: i64 = 9_007_199_254_740_991;

/// Minimum integer value representable without precision loss in IEEE-754 double (`-(2^53 - 1)`).
pub(crate) const MIN_SAFE_INT: i64 = -9_007_199_254_740_991;

/// Error returned when a value falls outside the JavaScript safe integer range.
#[derive(Debug, Error, PartialEq, Eq)]
#[error(
    "integer {value} is outside JavaScript safe integer range ({MIN_SAFE_INT}..={MAX_SAFE_INT})"
)]
pub(crate) struct SafeIntError {
    value: i128,
}

/// Signed 64-bit integer guaranteed to fit within JavaScript's `Number.MAX_SAFE_INTEGER` bounds.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, utoipa::ToSchema)]
#[serde(transparent)]
#[schema(value_type = i64, minimum = -9007199254740991.0, maximum = 9007199254740991.0)]
pub(crate) struct SafeInt(i64);

impl SafeInt {
    /// Creates a [`SafeInt`] if `value` is within [`MIN_SAFE_INT`]..=[`MAX_SAFE_INT`].
    pub(crate) fn try_new(value: i64) -> Result<Self, SafeIntError> {
        if (MIN_SAFE_INT..=MAX_SAFE_INT).contains(&value) {
            Ok(Self(value))
        } else {
            Err(SafeIntError {
                value: i128::from(value),
            })
        }
    }

    /// Returns the inner `i64` value.
    #[allow(dead_code)]
    pub(crate) fn get(self) -> i64 {
        self.0
    }
}

impl TryFrom<i64> for SafeInt {
    type Error = SafeIntError;

    fn try_from(value: i64) -> Result<Self, Self::Error> {
        Self::try_new(value)
    }
}

impl TryFrom<u128> for SafeInt {
    type Error = SafeIntError;

    fn try_from(value: u128) -> Result<Self, Self::Error> {
        if value <= MAX_SAFE_INT as u128 {
            Ok(Self(value as i64))
        } else {
            Err(SafeIntError {
                value: i128::try_from(value).unwrap_or(i128::MAX),
            })
        }
    }
}

impl<'de> Deserialize<'de> for SafeInt {
    fn deserialize<D>(deserializer: D) -> Result<Self, D::Error>
    where
        D: Deserializer<'de>,
    {
        let value = i64::deserialize(deserializer)?;
        Self::try_new(value).map_err(serde::de::Error::custom)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn accepts_safe_integer_bounds() {
        assert_eq!(SafeInt::try_new(0).map(SafeInt::get), Ok(0));
        assert_eq!(
            SafeInt::try_new(MAX_SAFE_INT).map(SafeInt::get),
            Ok(MAX_SAFE_INT)
        );
        assert_eq!(
            SafeInt::try_new(MIN_SAFE_INT).map(SafeInt::get),
            Ok(MIN_SAFE_INT)
        );
    }

    #[test]
    fn rejects_unsafe_integers() {
        assert_eq!(
            SafeInt::try_new(MAX_SAFE_INT + 1),
            Err(SafeIntError {
                value: i128::from(MAX_SAFE_INT + 1)
            })
        );
        assert_eq!(
            SafeInt::try_new(MIN_SAFE_INT - 1),
            Err(SafeIntError {
                value: i128::from(MIN_SAFE_INT - 1)
            })
        );
    }

    #[test]
    fn serde_round_trip_validates_bounds() {
        let valid: SafeInt = serde_json::from_str("42").expect("valid SafeInt");
        assert_eq!(valid.get(), 42);
        assert_eq!(serde_json::to_string(&valid).expect("serialize"), "42");

        let too_large: Result<SafeInt, _> = serde_json::from_str("9007199254740992");
        assert!(too_large.is_err());
    }
}
