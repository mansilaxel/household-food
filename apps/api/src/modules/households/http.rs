use axum::{
    Json, Router,
    extract::State,
    http::StatusCode,
    routing::{delete, get, patch, post},
};
use uuid::Uuid;

use crate::{
    http::{
        error::AppError,
        extract::{ApiJson, ApiPath},
    },
    modules::{
        auth::extractor::AuthUser,
        households::{
            dto::{
                AcceptInvitationRequest, AcceptInvitationResponse, ChangeRoleRequest,
                CreateHouseholdRequest, CreateInvitationRequest, HouseholdResponse,
                InvitationResponse, MemberResponse, PendingInvitationResponse,
                TransferOwnershipRequest, UpdateHouseholdRequest,
            },
            service,
        },
    },
    state::AppState,
};

pub fn routes() -> Router<AppState> {
    Router::new()
        .route("/households", get(list).post(create))
        .route("/households/{id}", get(get_one).patch(update))
        .route("/households/{id}/members", get(list_members))
        .route(
            "/households/{id}/members/{user_id}",
            patch(change_role).delete(remove_member),
        )
        .route("/households/{id}/membership", delete(leave))
        .route("/households/{id}/ownership", post(transfer_ownership))
        .route(
            "/households/{id}/invitations",
            get(list_invitations).post(create_invitation),
        )
        .route(
            "/households/{id}/invitations/{invitation_id}",
            delete(revoke_invitation),
        )
        .route("/invitations/accept", post(accept_invitation))
}

async fn list(
    State(state): State<AppState>,
    auth: AuthUser,
) -> Result<Json<Vec<HouseholdResponse>>, AppError> {
    Ok(Json(service::list(&state.pool, auth.user_id).await?))
}

async fn create(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiJson(input): ApiJson<CreateHouseholdRequest>,
) -> Result<(StatusCode, Json<HouseholdResponse>), AppError> {
    let household = service::create(&state.pool, auth.user_id, input).await?;
    Ok((StatusCode::CREATED, Json(household)))
}

async fn get_one(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
) -> Result<Json<HouseholdResponse>, AppError> {
    Ok(Json(
        service::get(&state.pool, auth.user_id, household_id).await?,
    ))
}

async fn update(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
    ApiJson(input): ApiJson<UpdateHouseholdRequest>,
) -> Result<Json<HouseholdResponse>, AppError> {
    Ok(Json(
        service::update(&state.pool, auth.user_id, household_id, input).await?,
    ))
}

async fn list_members(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
) -> Result<Json<Vec<MemberResponse>>, AppError> {
    Ok(Json(
        service::list_members(&state.pool, auth.user_id, household_id).await?,
    ))
}

async fn change_role(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath((household_id, target_user_id)): ApiPath<(Uuid, Uuid)>,
    ApiJson(input): ApiJson<ChangeRoleRequest>,
) -> Result<Json<MemberResponse>, AppError> {
    Ok(Json(
        service::change_member_role(
            &state.pool,
            auth.user_id,
            household_id,
            target_user_id,
            input.role,
        )
        .await?,
    ))
}

async fn remove_member(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath((household_id, target_user_id)): ApiPath<(Uuid, Uuid)>,
) -> Result<StatusCode, AppError> {
    service::remove_member(&state.pool, auth.user_id, household_id, target_user_id).await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn leave(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
) -> Result<StatusCode, AppError> {
    service::leave(&state.pool, auth.user_id, household_id).await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn transfer_ownership(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
    ApiJson(input): ApiJson<TransferOwnershipRequest>,
) -> Result<StatusCode, AppError> {
    service::transfer_ownership(&state.pool, auth.user_id, household_id, input.user_id).await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn list_invitations(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
) -> Result<Json<Vec<PendingInvitationResponse>>, AppError> {
    Ok(Json(
        service::list_invitations(&state.pool, auth.user_id, household_id).await?,
    ))
}

async fn create_invitation(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath(household_id): ApiPath<Uuid>,
    ApiJson(input): ApiJson<CreateInvitationRequest>,
) -> Result<(StatusCode, Json<InvitationResponse>), AppError> {
    let invitation =
        service::create_invitation(&state.pool, auth.user_id, household_id, input).await?;
    Ok((StatusCode::CREATED, Json(invitation)))
}

async fn revoke_invitation(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiPath((household_id, invitation_id)): ApiPath<(Uuid, Uuid)>,
) -> Result<StatusCode, AppError> {
    service::revoke_invitation(&state.pool, auth.user_id, household_id, invitation_id).await?;
    Ok(StatusCode::NO_CONTENT)
}

async fn accept_invitation(
    State(state): State<AppState>,
    auth: AuthUser,
    ApiJson(input): ApiJson<AcceptInvitationRequest>,
) -> Result<Json<AcceptInvitationResponse>, AppError> {
    state
        .rate_limiter
        .check("invitation_accept", &auth.user_id.to_string())?;
    Ok(Json(
        service::accept_invitation(&state.pool, auth.user_id, &input.token).await?,
    ))
}
