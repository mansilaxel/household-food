use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Role {
    Owner,
    Member,
    Restricted,
}

impl Role {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Owner => "owner",
            Self::Member => "member",
            Self::Restricted => "restricted",
        }
    }

    pub fn parse(value: &str) -> Option<Self> {
        match value {
            "owner" => Some(Self::Owner),
            "member" => Some(Self::Member),
            "restricted" => Some(Self::Restricted),
            _ => None,
        }
    }

    pub fn is_owner(self) -> bool {
        self == Self::Owner
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TrackingMode {
    PlanOnly,
    Cook,
    Optimizer,
}

impl TrackingMode {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::PlanOnly => "plan_only",
            Self::Cook => "cook",
            Self::Optimizer => "optimizer",
        }
    }

    pub fn parse(value: &str) -> Option<Self> {
        match value {
            "plan_only" => Some(Self::PlanOnly),
            "cook" => Some(Self::Cook),
            "optimizer" => Some(Self::Optimizer),
            _ => None,
        }
    }
}
