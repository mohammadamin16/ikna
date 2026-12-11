# AnkiWeb API reference

> Auto-generated from `proto/ankiweb.proto` by `npm run docs`. Protocol notes and
> the reverse-engineering story live in [`../README.md`](../README.md).

Every endpoint listed below is a **`POST`** to `https://<host>/svc/<group>/<action>`
with `Content-Type: application/octet-stream` and a protobuf-encoded request body;
the response body is protobuf of the matching `…Response` type.

Rows marked **GET** take query-string parameters instead of a body.

```
ankiweb.net    account · decks · search · shared · radmin
ankiuser.net   study · editor
```

The two hosts issue **different** session cookies. Sending an `ankiweb.net` cookie to
`ankiuser.net` returns `404`, not `403` — an easy trap.

## Endpoints

| host | path | request | response | notes |
|---|---|---|---|---|
| ankiweb | `POST /svc/account/get-account-status` | [`AccountGetAccountStatusRequest`](#accountgetaccountstatusrequest) | [`AccountGetAccountStatusResponse`](#accountgetaccountstatusresponse) | Is the session cookie valid? |
| ankiweb | `POST /svc/account/login` | [`AccountLoginRequest`](#accountloginrequest) | [`AccountLoginResponse`](#accountloginresponse) | Email + password → token (then `GET https://ankiuser.net/account/ankiuser-login?t=…`) |
| ankiweb | `POST /svc/account/get-settings` | [`AccountGetSettingsRequest`](#accountgetsettingsrequest) | [`AccountGetSettingsResponse`](#accountgetsettingsresponse) | Current email |
| ankiweb | `POST /svc/account/update-settings` | [`AccountUpdateSettingsRequest`](#accountupdatesettingsrequest) | [`AccountUpdateSettingsResponse`](#accountupdatesettingsresponse) | Change password or email |
| ankiweb | `POST /svc/account/total-media` | [`AccountTotalMediaRequest`](#accounttotalmediarequest) | [`AccountTotalMediaResponse`](#accounttotalmediaresponse) | Bytes used by media |
| ankiweb | `POST /svc/account/signup` | [`AccountSignupRequest`](#accountsignuprequest) | [`AccountSignupResponse`](#accountsignupresponse) | Create an account |
| ankiweb | `POST /svc/account/reset-password` | [`AccountResetPasswordRequest`](#accountresetpasswordrequest) | [`AccountResetPasswordResponse`](#accountresetpasswordresponse) | Send reset mail / set new password |
| ankiweb | `POST /svc/account/verify-email` | [`AccountVerifyEmailRequest`](#accountverifyemailrequest) | [`AccountVerifyEmailResponse`](#accountverifyemailresponse) | Redeem an email verification token |
| ankiweb | `POST /svc/account/resend-verification` | [`AccountResendVerificationRequest`](#accountresendverificationrequest) | [`AccountResendVerificationResponse`](#accountresendverificationresponse) | Resend the verification mail |
| ankiweb | `POST /svc/account/check-terms` | [`AccountCheckTermsRequest`](#accountchecktermsrequest) | [`AccountCheckTermsResponse`](#accountchecktermsresponse) | Has the user accepted the terms? |
| ankiweb | `POST /svc/account/confirm-terms` | [`AccountConfirmTermsRequest`](#accountconfirmtermsrequest) | [`AccountConfirmTermsResponse`](#accountconfirmtermsresponse) | Accept the terms |
| ankiweb | `POST /svc/account/remove-account` | [`AccountRemoveAccountRequest`](#accountremoveaccountrequest) | [`AccountRemoveAccountResponse`](#accountremoveaccountresponse) | Delete the account |
| ankiweb | `POST /svc/decks/deck-list-info` | [`DecksDeckListInfoRequest`](#decksdecklistinforequest) | [`DecksDeckListInfoResponse`](#decksdecklistinforesponse) | ★ Full deck tree with due counts |
| ankiweb | `POST /svc/decks/create-deck` | [`DecksCreateDeckRequest`](#deckscreatedeckrequest) | [`DecksCreateDeckResponse`](#deckscreatedeckresponse) | Create a deck (:: for nesting) |
| ankiweb | `POST /svc/decks/rename-deck` | [`DecksRenameDeckRequest`](#decksrenamedeckrequest) | [`DecksRenameDeckResponse`](#decksrenamedeckresponse) | Rename a deck |
| ankiweb | `POST /svc/decks/remove-deck` | [`DecksRemoveDeckRequest`](#decksremovedeckrequest) | [`DecksRemoveDeckResponse`](#decksremovedeckresponse) | Delete a deck |
| ankiweb | `POST /svc/decks/select-deck` | [`DecksSelectDeckRequest`](#decksselectdeckrequest) | [`DecksSelectDeckResponse`](#decksselectdeckresponse) | Set the deck new cards go into |
| ankiweb | `POST /svc/decks/deck-share-info` | [`DecksDeckShareInfoRequest`](#decksdeckshareinforequest) | [`DecksDeckShareInfoResponse`](#decksdeckshareinforesponse) | Upload metadata for a deck |
| ankiweb | `POST /svc/decks/deck-share` | [`DecksDeckShareRequest`](#decksdecksharerequest) | [`DecksDeckShareResponse`](#decksdeckshareresponse) | Publish a deck to the shared library |
| ankiweb | `POST /svc/decks/deck-share-state` | [`DecksDeckShareStateRequest`](#decksdecksharestaterequest) | [`DecksDeckShareStateResponse`](#decksdecksharestateresponse) | Does this deck have a shared copy? |
| ankiweb | `POST /svc/search/search` | [`SearchRequest`](#searchrequest) | [`SearchResponse`](#searchresponse) | ★ Anki search syntax → note ids + joined fields |
| ankiuser | `POST /svc/study/study-cards` | [`StudyCardsRequest`](#studycardsrequest) | [`StudyCardsResponse`](#studycardsresponse) | ★ Next cards, and submit an answer |
| ankiuser | `POST /svc/study/get-deck-limits` | [`StudyGetDeckLimitsRequest`](#studygetdecklimitsrequest) | [`StudyGetDeckLimitsResponse`](#studygetdecklimitsresponse) | Daily new/review limits |
| ankiuser | `POST /svc/study/set-deck-limits` | [`StudySetDeckLimitsRequest`](#studysetdecklimitsrequest) | [`StudySetDeckLimitsResponse`](#studysetdecklimitsresponse) | Change the daily limits |
| ankiuser | `POST /svc/study/upgrade-scheduler` | [`StudyUpgradeSchedulerRequest`](#studyupgradeschedulerrequest) | [`StudyUpgradeSchedulerResponse`](#studyupgradeschedulerresponse) | One-time SM-2 → FSRS scheduler upgrade |
| ankiuser | `POST /svc/editor/get-info-for-adding` | [`EditorGetInfoForAddingRequest`](#editorgetinfoforaddingrequest) | [`EditorGetInfoForAddingResponse`](#editorgetinfoforaddingresponse) | Notetypes + decks + fields for the Add screen |
| ankiuser | `POST /svc/editor/get-note-info` | [`EditorGetNoteInfoRequest`](#editorgetnoteinforequest) | [`EditorGetNoteInfoResponse`](#editorgetnoteinforesponse) | Fields and tags of one note |
| ankiuser | `POST /svc/editor/get-notetype-fields` | [`EditorGetNotetypeFieldsRequest`](#editorgetnotetypefieldsrequest) | [`EditorGetNotetypeFieldsResponse`](#editorgetnotetypefieldsresponse) | Field definitions of a notetype |
| ankiuser | `POST /svc/editor/add-or-update` | [`EditorAddOrUpdateRequest`](#editoraddorupdaterequest) | [`EditorAddOrUpdateResponse`](#editoraddorupdateresponse) | Create a note, or edit an existing one |
| ankiweb | `GET  /svc/shared/list-decks` | — _(query params)_ | [`SharedDeckListResponse`](#shareddecklistresponse) | ?search=&sort= |
| ankiweb | `GET  /svc/shared/list-addons` | — _(query params)_ | [`AddonListResponse`](#addonlistresponse) | ?search=&sort= |
| ankiweb | `GET  /svc/shared/item-info` | — _(query params)_ | [`SharedItemInfoResponse`](#sharediteminforesponse) | ?sharedId= |
| ankiweb | `POST /svc/shared/list-mine` | [`SharedListMineRequest`](#sharedlistminerequest) | [`SharedListMineResponse`](#sharedlistmineresponse) | Your uploads and reviews |
| ankiweb | `POST /svc/shared/get-own-review` | [`SharedGetOwnReviewRequest`](#sharedgetownreviewrequest) | [`SharedGetOwnReviewResponse`](#sharedgetownreviewresponse) | Your review of an item |
| ankiweb | `POST /svc/shared/set-own-review` | [`SharedSetOwnReviewRequest`](#sharedsetownreviewrequest) | [`SharedSetOwnReviewResponse`](#sharedsetownreviewresponse) | Post / update a review |
| ankiweb | `POST /svc/shared/reply-to-review` | [`SharedReplyToReviewRequest`](#sharedreplytoreviewrequest) | [`SharedReplyToReviewResponse`](#sharedreplytoreviewresponse) | Reply to someone's review |
| ankiweb | `POST /svc/shared/items-by-author` | [`SharedItemsByAuthorRequest`](#shareditemsbyauthorrequest) | [`SharedItemsByAuthorResponse`](#shareditemsbyauthorresponse) | Other items by the same author |
| ankiweb | `POST /svc/shared/get-addon-info` | [`SharedGetAddonInfoRequest`](#sharedgetaddoninforequest) | [`SharedGetAddonInfoResponse`](#sharedgetaddoninforesponse) | Add-on description + version branches |
| ankiweb | `POST /svc/shared/remove-item` | [`SharedRemoveItemRequest`](#sharedremoveitemrequest) | [`SharedRemoveItemResponse`](#sharedremoveitemresponse) | Unshare an item |
| ankiweb | `POST /svc/shared/report-copyright` | [`SharedReportCopyrightRequest`](#sharedreportcopyrightrequest) | [`SharedReportCopyrightResponse`](#sharedreportcopyrightresponse) | Copyright complaint |
| ankiweb | `POST /svc/shared/upload-addon` | [`AddonUploadRequest`](#addonuploadrequest) | [`AddonUploadResponse`](#addonuploadresponse) | Upload an add-on zip |

## Core messages

### DeckTreeNode

**`DeckTreeNode`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `deck_id` | `int64` |  |
| 2 | `name` | `string` |  |
| 3 | `children` | repeated [`DeckTreeNode`](#decktreenode) |  |
| 4 | `level` | `uint32` |  |
| 5 | `collapsed` | `bool` |  |
| 6 | `review_count` | `uint32` |  |
| 7 | `learn_count` | `uint32` |  |
| 8 | `new_count` | `uint32` |  |
| 9 | `intraday_learning` | `uint32` |  |
| 10 | `interday_learning_uncapped` | `uint32` |  |
| 11 | `new_uncapped` | `uint32` |  |
| 12 | `review_uncapped` | `uint32` |  |
| 13 | `total_in_deck` | `uint32` |  |
| 14 | `total_including_children` | `uint32` |  |
| 16 | `filtered` | `bool` |  |

### DecksDeckListInfoResponse

**`DecksDeckListInfoResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `top_node` | [`DeckTreeNode`](#decktreenode) |  |
| 2 | `current_deck_id` | `int64` |  |
| 3 | `collection_size_bytes` | `uint32` |  |
| 4 | `media_size_bytes` | `uint64` |  |

### SearchResponse

**`SearchResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `notes` | repeated [`SearchNote`](#searchnote) |  |
| 2 | `error` | `string` |  |

### SearchNote

**`SearchNote`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `note_id` | `int64` |  |
| 2 | `joined_fields` | `string` |  |

### StudyCardsResponse

**`StudyCardsResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `sched_ver` | `uint32` |  |
| 2 | `cards` | repeated [`QueuedCard`](#queuedcard) |  |
| 3 | `new_count` | `uint32` |  |
| 4 | `learn_count` | `uint32` |  |
| 5 | `review_count` | `uint32` |  |

### QueuedCard

**`QueuedCard`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `card_id` | `int64` |  |
| 2 | `question` | `string` |  |
| 3 | `answer` | `string` |  |
| 4 | `count_index` | `uint32` |  |
| 5 | `button_labels` | repeated `string` |  |
| 6 | `note_id` | `int64` |  |
| 7 | `template_index` | `uint32` |  |
| 8 | `next_states` | [`NextStates`](#nextstates) |  |

### CardAnswer

**`CardAnswer`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `card_id` | `int64` |  |
| 2 | `answer_button` | `uint32` |  |
| 3 | `time_taken_millis` | `uint32` |  |
| 4 | `answered_at_millis` | `int64` |  |
| 5 | `current_state` | [`SchedulingState`](#schedulingstate) |  |
| 6 | `next_state` | [`SchedulingState`](#schedulingstate) |  |

### NextStates

**`NextStates`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `current` | [`SchedulingState`](#schedulingstate) |  |
| 2 | `again` | [`SchedulingState`](#schedulingstate) |  |
| 3 | `hard` | [`SchedulingState`](#schedulingstate) |  |
| 4 | `good` | [`SchedulingState`](#schedulingstate) |  |
| 5 | `easy` | [`SchedulingState`](#schedulingstate) |  |

### SchedulingState

**`SchedulingState`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `normal` | [`SchedulingStateNormal`](#schedulingstatenormal) | `kind` |
| 2 | `filtered` | [`SchedulingStateFiltered`](#schedulingstatefiltered) | `kind` |
| 3 | `custom_data` | `string` |  |

### EditorGetNoteInfoResponse

**`EditorGetNoteInfoResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `fields` | repeated `string` |  |
| 2 | `notetype_fields` | repeated [`NotetypeField`](#notetypefield) |  |
| 3 | `tags` | `string` |  |

### EditorAddOrUpdateRequest

**`EditorAddOrUpdateRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `fields` | repeated `string` |  |
| 2 | `tags` | `string` |  |
| 3 | `add` | [`AddOrUpdateRequest_AddMode`](#addorupdaterequest_addmode) | `mode` |
| 4 | `edit` | [`AddOrUpdateRequest_EditMode`](#addorupdaterequest_editmode) | `mode` |

### EditorGetInfoForAddingResponse

**`EditorGetInfoForAddingResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `notetypes` | repeated [`Notetype`](#notetype) |  |
| 2 | `decks` | repeated [`DeckRef`](#deckref) |  |
| 3 | `current_deck_id` | `int64` |  |
| 4 | `current_notetype_id` | `int64` |  |
| 5 | `fields` | repeated [`NotetypeField`](#notetypefield) |  |

## All message types

<details>
<summary>174 messages, 11 enums — expand</summary>

### AccountLoginRequest

<a id="accountloginrequest"></a>
**`AccountLoginRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `username` | `string` |  |
| 2 | `password` | `string` |  |

### AccountLoginResponse

<a id="accountloginresponse"></a>
**`AccountLoginResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `status` | [`LoginResponseStatus`](#loginresponsestatus) |  |
| 2 | `token` | `string` |  |

### AccountCheckTermsRequest

<a id="accountchecktermsrequest"></a>
**`AccountCheckTermsRequest`** — empty message

### AccountCheckTermsResponse

<a id="accountchecktermsresponse"></a>
**`AccountCheckTermsResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `needs_to_confirm` | `bool` |  |

### AccountConfirmTermsRequest

<a id="accountconfirmtermsrequest"></a>
**`AccountConfirmTermsRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `agree_to_terms` | `bool` |  |

### AccountConfirmTermsResponse

<a id="accountconfirmtermsresponse"></a>
**`AccountConfirmTermsResponse`** — empty message

### AccountGetSettingsRequest

<a id="accountgetsettingsrequest"></a>
**`AccountGetSettingsRequest`** — empty message

### AccountGetSettingsResponse

<a id="accountgetsettingsresponse"></a>
**`AccountGetSettingsResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `current_email` | `string` |  |

### AccountUpdateSettingsRequest

<a id="accountupdatesettingsrequest"></a>
**`AccountUpdateSettingsRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `current_password` | `string` |  |
| 2 | `new_password` | `string` | `change` |
| 3 | `new_email` | `string` | `change` |

### AccountUpdateSettingsResponse

<a id="accountupdatesettingsresponse"></a>
**`AccountUpdateSettingsResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `result` | [`SettingsResult`](#settingsresult) |  |

### AccountTotalMediaRequest

<a id="accounttotalmediarequest"></a>
**`AccountTotalMediaRequest`** — empty message

### AccountTotalMediaResponse

<a id="accounttotalmediaresponse"></a>
**`AccountTotalMediaResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `total_bytes` | `uint64` |  |

### AccountRemoveAccountRequest

<a id="accountremoveaccountrequest"></a>
**`AccountRemoveAccountRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `current_password` | `string` |  |

### AccountRemoveAccountResponse

<a id="accountremoveaccountresponse"></a>
**`AccountRemoveAccountResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `status` | [`RemoveAccountStatus`](#removeaccountstatus) |  |
| 2 | `media_removed` | `uint32` |  |

### AccountSignupRequest

<a id="accountsignuprequest"></a>
**`AccountSignupRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `username` | `string` |  |
| 2 | `password` | `string` |  |

### AccountSignupResponse

<a id="accountsignupresponse"></a>
**`AccountSignupResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `status` | [`SignupStatus`](#signupstatus) |  |
| 2 | `ankiuser_login_token` | `string` |  |

### EmailSendingStatus

<a id="emailsendingstatus"></a>
**`EmailSendingStatus`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `updated` | `int64` |  |
| 2 | `progress` | [`SendingProgress`](#sendingprogress) |  |
| 3 | `email` | `string` |  |

### AccountVerifyEmailRequest

<a id="accountverifyemailrequest"></a>
**`AccountVerifyEmailRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `token` | `string` |  |

### AccountVerifyEmailResponse

<a id="accountverifyemailresponse"></a>
**`AccountVerifyEmailResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `token_verified` | `bool` | `state` |
| 2 | `sending_status` | [`EmailSendingStatus`](#emailsendingstatus) | `state` |

### AccountResendVerificationRequest

<a id="accountresendverificationrequest"></a>
**`AccountResendVerificationRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `hkey` | `string` |  |

### AccountResendVerificationResponse

<a id="accountresendverificationresponse"></a>
**`AccountResendVerificationResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `throttled` | `bool` |  |

### AccountResetPasswordRequest

<a id="accountresetpasswordrequest"></a>
**`AccountResetPasswordRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `email_to` | `string` | `action` |
| 2 | `check_token` | `string` | `action` |
| 3 | `new_password` | [`NewPassword`](#newpassword) | `action` |

### AccountResetPasswordResponse

<a id="accountresetpasswordresponse"></a>
**`AccountResetPasswordResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `send_email` | [`SendResetEmailResult`](#sendresetemailresult) | `result` |
| 2 | `token_ok` | `bool` | `result` |
| 3 | `set_new_password` | [`SetNewPasswordResult`](#setnewpasswordresult) | `result` |

### NewPassword

<a id="newpassword"></a>
**`NewPassword`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `token` | `string` |  |
| 2 | `new_password` | `string` |  |

### AccountGetAccountStatusRequest

<a id="accountgetaccountstatusrequest"></a>
**`AccountGetAccountStatusRequest`** — empty message

### AccountGetAccountStatusResponse

<a id="accountgetaccountstatusresponse"></a>
**`AccountGetAccountStatusResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `logged_in` | `bool` |  |
| 2 | `redirect_to` | `string` |  |

### DeckShareMetadata

<a id="decksharemetadata"></a>
**`DeckShareMetadata`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `title` | `string` |  |
| 2 | `tags` | `string` |  |
| 3 | `support_url` | `string` |  |
| 4 | `description` | `string` |  |
| 5 | `deck_id` | `int64` |  |
| 6 | `shared_id` | `uint32` |  |

### DecksDeckShareInfoRequest

<a id="decksdeckshareinforequest"></a>
**`DecksDeckShareInfoRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `deck_id` | `int64` |  |

### DecksDeckShareInfoResponse

<a id="decksdeckshareinforesponse"></a>
**`DecksDeckShareInfoResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `metadata` | [`DeckShareMetadata`](#decksharemetadata) |  |
| 2 | `is_large_user` | `bool` |  |
| 3 | `share_count` | `uint32` |  |

### DecksDeckShareRequest

<a id="decksdecksharerequest"></a>
**`DecksDeckShareRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `metadata` | [`DeckShareMetadata`](#decksharemetadata) |  |
| 2 | `confirm_copyright` | `bool` |  |

### DecksDeckShareResponse

<a id="decksdeckshareresponse"></a>
**`DecksDeckShareResponse`** — empty message

### DecksDeckShareStateRequest

<a id="decksdecksharestaterequest"></a>
**`DecksDeckShareStateRequest`** — empty message

### DecksDeckShareStateResponse

<a id="decksdecksharestateresponse"></a>
**`DecksDeckShareStateResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `state` | [`DeckShareState`](#decksharestate) |  |
| 2 | `shared_id` | `uint32` |  |

### Ordinal

<a id="ordinal"></a>
**`Ordinal`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `val` | `uint32` |  |

### NotetypeField

<a id="notetypefield"></a>
**`NotetypeField`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `ord` | [`Ordinal`](#ordinal) |  |
| 2 | `name` | `string` |  |
| 5 | `config` | [`NotetypeFieldConfig`](#notetypefieldconfig) |  |

### NotetypeFieldConfig

<a id="notetypefieldconfig"></a>
**`NotetypeFieldConfig`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `sticky` | `bool` |  |
| 2 | `rtl` | `bool` |  |
| 3 | `font_name` | `string` |  |
| 4 | `font_size` | `uint32` |  |
| 5 | `description` | `string` |  |
| 6 | `plain_text` | `bool` |  |
| 7 | `collapsed` | `bool` |  |
| 8 | `exclude_from_search` | `bool` |  |
| 9 | `id` | `int64` |  |
| 10 | `tag` | `uint32` |  |
| 11 | `prevent_deletion` | `bool` |  |
| 255 | `other` | `bytes` |  |

### Notetype

<a id="notetype"></a>
**`Notetype`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `id` | `int64` |  |
| 2 | `name` | `string` |  |

### EditorAddOrUpdateRequest

<a id="editoraddorupdaterequest"></a>
**`EditorAddOrUpdateRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `fields` | repeated `string` |  |
| 2 | `tags` | `string` |  |
| 3 | `add` | [`AddOrUpdateRequest_AddMode`](#addorupdaterequest_addmode) | `mode` |
| 4 | `edit` | [`AddOrUpdateRequest_EditMode`](#addorupdaterequest_editmode) | `mode` |

### AddOrUpdateRequest_AddMode

<a id="addorupdaterequest_addmode"></a>
**`AddOrUpdateRequest_AddMode`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `notetype_id` | `int64` |  |
| 2 | `deck_id` | `int64` |  |

### AddOrUpdateRequest_EditMode

<a id="addorupdaterequest_editmode"></a>
**`AddOrUpdateRequest_EditMode`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `note_id` | `int64` |  |

### EditorAddOrUpdateResponse

<a id="editoraddorupdateresponse"></a>
**`EditorAddOrUpdateResponse`** — empty message

### EditorGetNoteInfoRequest

<a id="editorgetnoteinforequest"></a>
**`EditorGetNoteInfoRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `note_id` | `int64` |  |

### EditorGetNoteInfoResponse

<a id="editorgetnoteinforesponse"></a>
**`EditorGetNoteInfoResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `fields` | repeated `string` |  |
| 2 | `notetype_fields` | repeated [`NotetypeField`](#notetypefield) |  |
| 3 | `tags` | `string` |  |

### MediaFile

<a id="mediafile"></a>
**`MediaFile`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `filename` | `string` |  |
| 2 | `size` | `uint32` |  |
| 3 | `modified_secs` | `uint32` |  |

### DeckTreeNode

<a id="decktreenode"></a>
**`DeckTreeNode`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `deck_id` | `int64` |  |
| 2 | `name` | `string` |  |
| 3 | `children` | repeated [`DeckTreeNode`](#decktreenode) |  |
| 4 | `level` | `uint32` |  |
| 5 | `collapsed` | `bool` |  |
| 6 | `review_count` | `uint32` |  |
| 7 | `learn_count` | `uint32` |  |
| 8 | `new_count` | `uint32` |  |
| 9 | `intraday_learning` | `uint32` |  |
| 10 | `interday_learning_uncapped` | `uint32` |  |
| 11 | `new_uncapped` | `uint32` |  |
| 12 | `review_uncapped` | `uint32` |  |
| 13 | `total_in_deck` | `uint32` |  |
| 14 | `total_including_children` | `uint32` |  |
| 16 | `filtered` | `bool` |  |

### DeckRef

<a id="deckref"></a>
**`DeckRef`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `id` | `int64` |  |
| 2 | `name` | `string` |  |

### MemoryState

<a id="memorystate"></a>
**`MemoryState`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `stability` | `float` |  |
| 2 | `difficulty` | `float` |  |

### SchedulingState

<a id="schedulingstate"></a>
**`SchedulingState`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `normal` | [`SchedulingStateNormal`](#schedulingstatenormal) | `kind` |
| 2 | `filtered` | [`SchedulingStateFiltered`](#schedulingstatefiltered) | `kind` |
| 3 | `custom_data` | `string` |  |

### SchedulingStateNew

<a id="schedulingstatenew"></a>
**`SchedulingStateNew`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `position` | `uint32` |  |

### SchedulingStateLearning

<a id="schedulingstatelearning"></a>
**`SchedulingStateLearning`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `remaining_steps` | `uint32` |  |
| 2 | `scheduled_secs` | `uint32` |  |
| 3 | `elapsed_secs` | `uint32` |  |
| 6 | `memory_state` | [`MemoryState`](#memorystate) |  |

### SchedulingStateReview

<a id="schedulingstatereview"></a>
**`SchedulingStateReview`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `scheduled_days` | `uint32` |  |
| 2 | `elapsed_days` | `uint32` |  |
| 3 | `ease_factor` | `float` |  |
| 4 | `lapses` | `uint32` |  |
| 5 | `leeched` | `bool` |  |
| 6 | `memory_state` | [`MemoryState`](#memorystate) |  |

### SchedulingStateRelearning

<a id="schedulingstaterelearning"></a>
**`SchedulingStateRelearning`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `review` | [`SchedulingStateReview`](#schedulingstatereview) |  |
| 2 | `learning` | [`SchedulingStateLearning`](#schedulingstatelearning) |  |

### SchedulingStateNormal

<a id="schedulingstatenormal"></a>
**`SchedulingStateNormal`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `new` | [`SchedulingStateNew`](#schedulingstatenew) | `kind` |
| 2 | `learning` | [`SchedulingStateLearning`](#schedulingstatelearning) | `kind` |
| 3 | `review` | [`SchedulingStateReview`](#schedulingstatereview) | `kind` |
| 4 | `relearning` | [`SchedulingStateRelearning`](#schedulingstaterelearning) | `kind` |

### SchedulingStatePreview

<a id="schedulingstatepreview"></a>
**`SchedulingStatePreview`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `scheduled_secs` | `uint32` |  |
| 2 | `finished` | `bool` |  |

### SchedulingStateReschedulingFilter

<a id="schedulingstatereschedulingfilter"></a>
**`SchedulingStateReschedulingFilter`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `original_state` | [`SchedulingStateNormal`](#schedulingstatenormal) |  |

### SchedulingStateFiltered

<a id="schedulingstatefiltered"></a>
**`SchedulingStateFiltered`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `preview` | [`SchedulingStatePreview`](#schedulingstatepreview) | `kind` |
| 2 | `rescheduling` | [`SchedulingStateReschedulingFilter`](#schedulingstatereschedulingfilter) | `kind` |

### NextStates

<a id="nextstates"></a>
**`NextStates`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `current` | [`SchedulingState`](#schedulingstate) |  |
| 2 | `again` | [`SchedulingState`](#schedulingstate) |  |
| 3 | `hard` | [`SchedulingState`](#schedulingstate) |  |
| 4 | `good` | [`SchedulingState`](#schedulingstate) |  |
| 5 | `easy` | [`SchedulingState`](#schedulingstate) |  |

### DecksDeckListInfoRequest

<a id="decksdecklistinforequest"></a>
**`DecksDeckListInfoRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `minutes_west_of_utc` | `int32` |  |

### DecksDeckListInfoResponse

<a id="decksdecklistinforesponse"></a>
**`DecksDeckListInfoResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `top_node` | [`DeckTreeNode`](#decktreenode) |  |
| 2 | `current_deck_id` | `int64` |  |
| 3 | `collection_size_bytes` | `uint32` |  |
| 4 | `media_size_bytes` | `uint64` |  |

### SearchRequest

<a id="searchrequest"></a>
**`SearchRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `search` | `string` |  |

### SearchResponse

<a id="searchresponse"></a>
**`SearchResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `notes` | repeated [`SearchNote`](#searchnote) |  |
| 2 | `error` | `string` |  |

### SearchNote

<a id="searchnote"></a>
**`SearchNote`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `note_id` | `int64` |  |
| 2 | `joined_fields` | `string` |  |

### DecksSelectDeckRequest

<a id="decksselectdeckrequest"></a>
**`DecksSelectDeckRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `deck_id` | `int64` |  |

### DecksSelectDeckResponse

<a id="decksselectdeckresponse"></a>
**`DecksSelectDeckResponse`** — empty message

### DecksRemoveDeckRequest

<a id="decksremovedeckrequest"></a>
**`DecksRemoveDeckRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `deck_id` | `int64` |  |

### DecksRemoveDeckResponse

<a id="decksremovedeckresponse"></a>
**`DecksRemoveDeckResponse`** — empty message

### DecksRenameDeckRequest

<a id="decksrenamedeckrequest"></a>
**`DecksRenameDeckRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `deck_id` | `int64` |  |
| 2 | `new_name` | `string` |  |

### DecksRenameDeckResponse

<a id="decksrenamedeckresponse"></a>
**`DecksRenameDeckResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `error` | `string` |  |

### StudyGetDeckLimitsRequest

<a id="studygetdecklimitsrequest"></a>
**`StudyGetDeckLimitsRequest`** — empty message

### StudyGetDeckLimitsResponse

<a id="studygetdecklimitsresponse"></a>
**`StudyGetDeckLimitsResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `new` | `uint32` |  |
| 2 | `review` | `uint32` |  |
| 3 | `error` | `string` |  |
| 4 | `new_cards_ignore_review_limit` | `bool` |  |

### StudySetDeckLimitsRequest

<a id="studysetdecklimitsrequest"></a>
**`StudySetDeckLimitsRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `new` | `uint32` |  |
| 2 | `review` | `uint32` |  |
| 3 | `new_cards_ignore_review_limit` | `bool` |  |

### StudySetDeckLimitsResponse

<a id="studysetdecklimitsresponse"></a>
**`StudySetDeckLimitsResponse`** — empty message

### EditorGetNotetypeFieldsRequest

<a id="editorgetnotetypefieldsrequest"></a>
**`EditorGetNotetypeFieldsRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `notetype_id` | `int64` |  |

### EditorGetNotetypeFieldsResponse

<a id="editorgetnotetypefieldsresponse"></a>
**`EditorGetNotetypeFieldsResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `fields` | repeated [`NotetypeField`](#notetypefield) |  |

### EditorGetInfoForAddingRequest

<a id="editorgetinfoforaddingrequest"></a>
**`EditorGetInfoForAddingRequest`** — empty message

### EditorGetInfoForAddingResponse

<a id="editorgetinfoforaddingresponse"></a>
**`EditorGetInfoForAddingResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `notetypes` | repeated [`Notetype`](#notetype) |  |
| 2 | `decks` | repeated [`DeckRef`](#deckref) |  |
| 3 | `current_deck_id` | `int64` |  |
| 4 | `current_notetype_id` | `int64` |  |
| 5 | `fields` | repeated [`NotetypeField`](#notetypefield) |  |

### StudyCardsRequest

<a id="studycardsrequest"></a>
**`StudyCardsRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `answer` | [`CardAnswer`](#cardanswer) |  |
| 2 | `next_card_id` | `int64` |  |

### StudyCardsResponse

<a id="studycardsresponse"></a>
**`StudyCardsResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `sched_ver` | `uint32` |  |
| 2 | `cards` | repeated [`QueuedCard`](#queuedcard) |  |
| 3 | `new_count` | `uint32` |  |
| 4 | `learn_count` | `uint32` |  |
| 5 | `review_count` | `uint32` |  |

### CardAnswer

<a id="cardanswer"></a>
**`CardAnswer`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `card_id` | `int64` |  |
| 2 | `answer_button` | `uint32` |  |
| 3 | `time_taken_millis` | `uint32` |  |
| 4 | `answered_at_millis` | `int64` |  |
| 5 | `current_state` | [`SchedulingState`](#schedulingstate) |  |
| 6 | `next_state` | [`SchedulingState`](#schedulingstate) |  |

### QueuedCard

<a id="queuedcard"></a>
**`QueuedCard`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `card_id` | `int64` |  |
| 2 | `question` | `string` |  |
| 3 | `answer` | `string` |  |
| 4 | `count_index` | `uint32` |  |
| 5 | `button_labels` | repeated `string` |  |
| 6 | `note_id` | `int64` |  |
| 7 | `template_index` | `uint32` |  |
| 8 | `next_states` | [`NextStates`](#nextstates) |  |

### DecksCreateDeckRequest

<a id="deckscreatedeckrequest"></a>
**`DecksCreateDeckRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `name` | `string` |  |

### DecksCreateDeckResponse

<a id="deckscreatedeckresponse"></a>
**`DecksCreateDeckResponse`** — empty message

### StudyUpgradeSchedulerRequest

<a id="studyupgradeschedulerrequest"></a>
**`StudyUpgradeSchedulerRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `v3` | `bool` |  |

### StudyUpgradeSchedulerResponse

<a id="studyupgradeschedulerresponse"></a>
**`StudyUpgradeSchedulerResponse`** — empty message

### RevlogExportOptions

<a id="revlogexportoptions"></a>
**`RevlogExportOptions`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `min_revlogs` | `uint32` |  |
| 2 | `max_users` | `uint32` |  |

### RadminLookupUsersRequest

<a id="radminlookupusersrequest"></a>
**`RadminLookupUsersRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `search` | repeated `string` |  |

### RadminLookupUsersResponse

<a id="radminlookupusersresponse"></a>
**`RadminLookupUsersResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `matched_users` | repeated [`UserMatch`](#usermatch) |  |
| 2 | `first_match` | [`UserInfo`](#userinfo) |  |
| 3 | `ip_match` | `bool` |  |

### UserMatch

<a id="usermatch"></a>
**`UserMatch`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `id` | `uint32` |  |
| 2 | `name` | `string` |  |

### RadminGetUserInfoRequest

<a id="radmingetuserinforequest"></a>
**`RadminGetUserInfoRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_id` | `uint32` |  |

### RadminGetUserInfoResponse

<a id="radmingetuserinforesponse"></a>
**`RadminGetUserInfoResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user` | [`UserInfo`](#userinfo) |  |

### UserInfo

<a id="userinfo"></a>
**`UserInfo`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `id` | `uint32` |  |
| 2 | `name` | `string` |  |
| 3 | `first_access` | `string` |  |
| 4 | `last_access` | `string` |  |
| 5 | `ip` | `string` |  |
| 6 | `collection_bytes` | `uint32` |  |
| 7 | `media_bytes` | `uint64` |  |
| 8 | `syncers` | repeated [`UserSyncer`](#usersyncer) |  |
| 9 | `shared_items` | `uint32` |  |
| 10 | `shared_reviews` | `uint32` |  |
| 11 | `last_note` | `string` |  |
| 12 | `email_verified` | `string` |  |
| 13 | `removed_at` | `string` |  |
| 14 | `shard` | `uint32` |  |

### UserSyncer

<a id="usersyncer"></a>
**`UserSyncer`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `rust_id` | `string` |  |
| 2 | `client_id` | `string` |  |
| 3 | `last_sync` | `string` |  |

### RadminGetCollectionBackupsRequest

<a id="radmingetcollectionbackupsrequest"></a>
**`RadminGetCollectionBackupsRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_id` | `uint32` |  |

### RadminGetCollectionBackupsResponse

<a id="radmingetcollectionbackupsresponse"></a>
**`RadminGetCollectionBackupsResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `backups` | repeated [`CollectionBackup`](#collectionbackup) |  |

### CollectionBackup

<a id="collectionbackup"></a>
**`CollectionBackup`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `id` | `string` |  |
| 2 | `ts` | `string` |  |
| 3 | `size` | `uint32` |  |

### RadminRestoreCollectionBackupRequest

<a id="radminrestorecollectionbackuprequest"></a>
**`RadminRestoreCollectionBackupRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_id` | `uint32` |  |
| 2 | `version` | `string` |  |

### RadminRestoreCollectionBackupResponse

<a id="radminrestorecollectionbackupresponse"></a>
**`RadminRestoreCollectionBackupResponse`** — empty message

### RadminAllSharedItemsRequest

<a id="radminallshareditemsrequest"></a>
**`RadminAllSharedItemsRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_id` | `uint32` |  |

### RadminAllSharedItemsResponse

<a id="radminallshareditemsresponse"></a>
**`RadminAllSharedItemsResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `items` | repeated [`SharedItem`](#shareditem) |  |
| 2 | `reviews` | repeated [`SharedReview`](#sharedreview) |  |

### SharedItem

<a id="shareditem"></a>
**`SharedItem`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `id` | `uint32` |  |
| 2 | `name` | `string` |  |
| 3 | `downloads` | `uint32` |  |

### SharedReview

<a id="sharedreview"></a>
**`SharedReview`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `ts` | `uint32` |  |
| 2 | `text` | `string` |  |
| 3 | `thumbs_up` | `bool` |  |

### RadminClearReviewsRequest

<a id="radminclearreviewsrequest"></a>
**`RadminClearReviewsRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_id` | `uint32` |  |
| 2 | `mode` | [`ClearReviewsMode`](#clearreviewsmode) |  |

### RadminClearReviewsResponse

<a id="radminclearreviewsresponse"></a>
**`RadminClearReviewsResponse`** — empty message

### RadminEmailStatusRequest

<a id="radminemailstatusrequest"></a>
**`RadminEmailStatusRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `email` | `string` |  |
| 2 | `action` | [`EmailStatusAction`](#emailstatusaction) |  |

### RadminEmailStatusResponse

<a id="radminemailstatusresponse"></a>
**`RadminEmailStatusResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `sent` | `string` |  |
| 2 | `changed` | `string` |  |
| 3 | `verified` | `string` |  |
| 4 | `state` | `string` |  |

### RadminSupportNotesRequest

<a id="radminsupportnotesrequest"></a>
**`RadminSupportNotesRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_id` | `uint32` |  |
| 2 | `new_note` | `string` |  |

### SupportNote

<a id="supportnote"></a>
**`SupportNote`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `text` | `string` |  |
| 2 | `author` | `string` |  |
| 3 | `timestamp` | `int64` |  |

### RadminSupportNotesResponse

<a id="radminsupportnotesresponse"></a>
**`RadminSupportNotesResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `notes` | repeated [`SupportNote`](#supportnote) |  |

### RadminRestoreMediaRequest

<a id="radminrestoremediarequest"></a>
**`RadminRestoreMediaRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_id` | `uint32` |  |
| 2 | `days` | `uint32` |  |
| 3 | `dry_run` | `bool` |  |

### RadminRestoreMediaResponse

<a id="radminrestoremediaresponse"></a>
**`RadminRestoreMediaResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `files_processed` | `uint32` |  |

### RadminFixMediaRequest

<a id="radminfixmediarequest"></a>
**`RadminFixMediaRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_id` | `uint32` |  |
| 2 | `dry_run` | `bool` |  |

### RadminFixMediaResponse

<a id="radminfixmediaresponse"></a>
**`RadminFixMediaResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `files_processed` | `uint32` |  |

### ListMediaRequest

<a id="listmediarequest"></a>
**`ListMediaRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_id` | `uint32` |  |

### ListMediaResponse

<a id="listmediaresponse"></a>
**`ListMediaResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `entries` | repeated [`MediaFile`](#mediafile) |  |

### RadminMoveAddonRequest

<a id="radminmoveaddonrequest"></a>
**`RadminMoveAddonRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `shared_id` | `uint32` |  |
| 2 | `target_user_id` | `uint32` |  |

### RadminMoveAddonResponse

<a id="radminmoveaddonresponse"></a>
**`RadminMoveAddonResponse`** — empty message

### RadminDumpAllAddonsRequest

<a id="radmindumpalladdonsrequest"></a>
**`RadminDumpAllAddonsRequest`** — empty message

### RadminDumpAllAddonsResponse

<a id="radmindumpalladdonsresponse"></a>
**`RadminDumpAllAddonsResponse`** — empty message

### RadminMigrateUserRequest

<a id="radminmigrateuserrequest"></a>
**`RadminMigrateUserRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_id` | `uint32` |  |
| 2 | `target_shard` | `uint32` |  |

### RadminMigrateUserResponse

<a id="radminmigrateuserresponse"></a>
**`RadminMigrateUserResponse`** — empty message

### RadminMigrateUsersRequest

<a id="radminmigrateusersrequest"></a>
**`RadminMigrateUsersRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `source_shard` | `uint32` |  |
| 2 | `target_shard` | `uint32` |  |
| 3 | `count` | `uint32` |  |

### RadminMigrateUsersResponse

<a id="radminmigrateusersresponse"></a>
**`RadminMigrateUsersResponse`** — empty message

### RadminBalanceUsersRequest

<a id="radminbalanceusersrequest"></a>
**`RadminBalanceUsersRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `batch_size` | `uint32` |  |
| 2 | `batch_count` | `uint32` |  |
| 3 | `shards_to_drain` | `string` |  |

### RadminBalanceUsersResponse

<a id="radminbalanceusersresponse"></a>
**`RadminBalanceUsersResponse`** — empty message

### RadminBanUserRequest

<a id="radminbanuserrequest"></a>
**`RadminBanUserRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_id` | `uint32` |  |

### RadminBanUserResponse

<a id="radminbanuserresponse"></a>
**`RadminBanUserResponse`** — empty message

### RadminBecomeUserRequest

<a id="radminbecomeuserrequest"></a>
**`RadminBecomeUserRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_id` | `uint32` |  |

### RadminBecomeUserResponse

<a id="radminbecomeuserresponse"></a>
**`RadminBecomeUserResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `token` | `string` |  |

### RadminExportRevlogsRequest

<a id="radminexportrevlogsrequest"></a>
**`RadminExportRevlogsRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `shard` | `uint32` |  |
| 2 | `options` | [`RevlogExportOptions`](#revlogexportoptions) |  |

### RadminExportRevlogsResponse

<a id="radminexportrevlogsresponse"></a>
**`RadminExportRevlogsResponse`** — empty message

### RadminRecalculateRatingsRequest

<a id="radminrecalculateratingsrequest"></a>
**`RadminRecalculateRatingsRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `shared_id` | `uint32` |  |

### RadminRecalculateRatingsResponse

<a id="radminrecalculateratingsresponse"></a>
**`RadminRecalculateRatingsResponse`** — empty message

### RadminBulkRemoveReviewsRequest

<a id="radminbulkremovereviewsrequest"></a>
**`RadminBulkRemoveReviewsRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_ids` | repeated `uint32` |  |
| 2 | `reason` | `string` |  |

### RadminBulkRemoveReviewsResponse

<a id="radminbulkremovereviewsresponse"></a>
**`RadminBulkRemoveReviewsResponse`** — empty message

### RadminBulkDisableSharingRequest

<a id="radminbulkdisablesharingrequest"></a>
**`RadminBulkDisableSharingRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `user_ids` | repeated `uint32` |  |
| 2 | `reason` | `string` |  |

### RadminBulkDisableSharingResponse

<a id="radminbulkdisablesharingresponse"></a>
**`RadminBulkDisableSharingResponse`** — empty message

### DeckSampleNote

<a id="decksamplenote"></a>
**`DeckSampleNote`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `fields` | repeated [`SampleField`](#samplefield) |  |

### SampleField

<a id="samplefield"></a>
**`SampleField`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `name` | `string` |  |
| 2 | `value` | `string` |  |

### SharedItemInfoResponse

<a id="sharediteminforesponse"></a>
**`SharedItemInfoResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `available` | [`SharedItemListing`](#shareditemlisting) | `kind` |
| 2 | `missing` | `bool` | `kind` |
| 3 | `access_denied` | `bool` | `kind` |

### SharedItemListing

<a id="shareditemlisting"></a>
**`SharedItemListing`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `reviews` | repeated [`Review`](#review) |  |
| 4 | `is_owner` | `bool` |  |
| 5 | `title` | `string` |  |
| 6 | `tags` | `string` |  |
| 7 | `size` | `uint32` |  |
| 8 | `last_updated` | `int64` |  |
| 9 | `description` | `string` |  |
| 10 | `deck` | [`DeckInfo`](#deckinfo) | `kind` |
| 11 | `addon` | [`AddonInfo2`](#addoninfo2) | `kind` |
| 12 | `support_url` | `string` |  |
| 13 | `items_shared_by_user` | `uint32` |  |
| 14 | `admin_info` | [`AdminInfo`](#admininfo) |  |
| 15 | `just_uploaded` | `bool` |  |
| 16 | `is_suspended` | `bool` |  |
| 17 | `is_copyright_holder` | `bool` |  |
| 18 | `thumbs_up` | `uint32` |  |
| 19 | `thumbs_down` | `uint32` |  |
| 20 | `original_deck_name` | `string` |  |
| 21 | `too_new_for_rating` | `bool` |  |

### AdminInfo

<a id="admininfo"></a>
**`AdminInfo`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `sharer_email` | `string` |  |
| 2 | `sharer_ip` | `string` |  |
| 3 | `downloads` | `uint32` |  |

### Review

<a id="review"></a>
**`Review`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `post_timestamp` | `int64` |  |
| 2 | `thumbs_up` | `bool` |  |
| 4 | `body` | `string` |  |
| 5 | `reply_text` | `string` |  |
| 6 | `reply_timestamp` | `int64` |  |
| 7 | `reviewer_email_if_admin` | `string` |  |
| 8 | `reviewer_ip_if_admin` | `string` |  |

### DeckInfo

<a id="deckinfo"></a>
**`DeckInfo`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `notes` | `uint32` |  |
| 2 | `audio` | `uint32` |  |
| 3 | `images` | `uint32` |  |
| 4 | `sample_notes` | repeated [`DeckSampleNote`](#decksamplenote) |  |
| 5 | `download_key` | `string` |  |

### AddonInfo2

<a id="addoninfo2"></a>
**`AddonInfo2`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `v2_0` | `bool` |  |
| 2 | `v2_1` | `bool` |  |
| 3 | `versions` | repeated [`AddonVersion`](#addonversion) |  |

### AddonVersion

<a id="addonversion"></a>
**`AddonVersion`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `description` | `string` |  |
| 2 | `updated_at_secs` | `int64` |  |

### SharedGetOwnReviewRequest

<a id="sharedgetownreviewrequest"></a>
**`SharedGetOwnReviewRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `shared_id` | `uint32` |  |

### SharedGetOwnReviewResponse

<a id="sharedgetownreviewresponse"></a>
**`SharedGetOwnReviewResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `review` | [`ReviewContent`](#reviewcontent) |  |
| 2 | `shared_item_title` | `string` |  |
| 3 | `support_page` | `string` |  |

### ReviewContent

<a id="reviewcontent"></a>
**`ReviewContent`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `body` | `string` |  |
| 2 | `thumbs_up` | `bool` |  |

### SharedSetOwnReviewRequest

<a id="sharedsetownreviewrequest"></a>
**`SharedSetOwnReviewRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `shared_id` | `uint32` |  |
| 2 | `review` | [`ReviewContent`](#reviewcontent) |  |

### SharedSetOwnReviewResponse

<a id="sharedsetownreviewresponse"></a>
**`SharedSetOwnReviewResponse`** — empty message

### SharedReportCopyrightRequest

<a id="sharedreportcopyrightrequest"></a>
**`SharedReportCopyrightRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `shared_id` | `uint32` |  |

### SharedReportCopyrightResponse

<a id="sharedreportcopyrightresponse"></a>
**`SharedReportCopyrightResponse`** — empty message

### SharedItemsByAuthorRequest

<a id="shareditemsbyauthorrequest"></a>
**`SharedItemsByAuthorRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `shared_id` | `uint32` |  |

### SharedItemsByAuthorResponse

<a id="shareditemsbyauthorresponse"></a>
**`SharedItemsByAuthorResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `items` | repeated [`AuthorItem`](#authoritem) |  |

### AuthorItem

<a id="authoritem"></a>
**`AuthorItem`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `shared_id` | `uint32` |  |
| 2 | `title` | `string` |  |

### SharedDeckListResponse

<a id="shareddecklistresponse"></a>
**`SharedDeckListResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `rows` | repeated [`DeckListingRow`](#decklistingrow) |  |

### DeckListingRow

<a id="decklistingrow"></a>
**`DeckListingRow`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `id` | `uint32` |  |
| 2 | `title` | `string` |  |
| 3 | `thumbs_up` | `uint32` |  |
| 4 | `thumbs_down` | `uint32` |  |
| 5 | `mtime` | `int64` |  |
| 6 | `notes` | `uint32` |  |
| 7 | `audio` | `uint32` |  |
| 8 | `images` | `uint32` |  |

### AddonListResponse

<a id="addonlistresponse"></a>
**`AddonListResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `rows` | repeated [`AddonListingRow`](#addonlistingrow) |  |
| 2 | `user_upload_status` | [`UserUploadStatus`](#useruploadstatus) |  |

### AddonListingRow

<a id="addonlistingrow"></a>
**`AddonListingRow`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `id` | `uint32` |  |
| 2 | `title` | `string` |  |
| 3 | `thumbs_up` | `uint32` |  |
| 4 | `thumbs_down` | `uint32` |  |
| 5 | `mtime` | `int64` |  |
| 6 | `max_supported_version` | `int32` |  |

### SharedListMineRequest

<a id="sharedlistminerequest"></a>
**`SharedListMineRequest`** — empty message

### SharedListMineResponse

<a id="sharedlistmineresponse"></a>
**`SharedListMineResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `items` | repeated [`OwnedItem`](#owneditem) |  |
| 2 | `reviews` | repeated [`OwnedReview`](#ownedreview) |  |
| 3 | `expired_decks` | repeated `string` |  |

### OwnedItem

<a id="owneditem"></a>
**`OwnedItem`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `id` | `uint32` |  |
| 2 | `title` | `string` |  |
| 3 | `thumbs_up` | `uint32` |  |
| 4 | `thumbs_down` | `uint32` |  |
| 5 | `mtime` | `int64` |  |
| 6 | `downloads` | `uint32` |  |
| 7 | `max_supported_version` | `int32` |  |

### OwnedReview

<a id="ownedreview"></a>
**`OwnedReview`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `review` | [`Review`](#review) |  |
| 2 | `item_id` | `uint32` |  |
| 3 | `hash` | `uint32` |  |

### SharedReplyToReviewRequest

<a id="sharedreplytoreviewrequest"></a>
**`SharedReplyToReviewRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `shared_id` | `uint32` |  |
| 2 | `hash` | `uint32` |  |
| 3 | `body` | `string` |  |

### SharedReplyToReviewResponse

<a id="sharedreplytoreviewresponse"></a>
**`SharedReplyToReviewResponse`** — empty message

### SharedGetAddonInfoRequest

<a id="sharedgetaddoninforequest"></a>
**`SharedGetAddonInfoRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `addon_id` | `uint32` |  |

### SharedGetAddonInfoResponse

<a id="sharedgetaddoninforesponse"></a>
**`SharedGetAddonInfoResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `addon` | [`AddonEntry`](#addonentry) |  |

### AddonEntry

<a id="addonentry"></a>
**`AddonEntry`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `addon_id` | `uint32` |  |
| 2 | `title` | `string` |  |
| 3 | `tags` | `string` |  |
| 4 | `support_url` | `string` |  |
| 5 | `description` | `string` |  |
| 6 | `branches` | repeated [`AddonBranch`](#addonbranch) |  |

### AddonBranch

<a id="addonbranch"></a>
**`AddonBranch`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `min_version` | `uint32` |  |
| 2 | `max_version` | `int32` |  |

### AddonUploadRequest

<a id="addonuploadrequest"></a>
**`AddonUploadRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `info` | [`AddonEntry`](#addonentry) |  |
| 2 | `file` | [`AddonUploadFile`](#addonuploadfile) |  |

### AddonUploadFile

<a id="addonuploadfile"></a>
**`AddonUploadFile`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `zip_data` | `bytes` |  |
| 2 | `branch_index` | `uint32` |  |

### UploadAddonResponse

<a id="uploadaddonresponse"></a>
**`UploadAddonResponse`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `addon_id` | `uint32` |  |

### SharedRemoveItemRequest

<a id="sharedremoveitemrequest"></a>
**`SharedRemoveItemRequest`**

| # | field | type | oneof |
|---|---|---|---|
| 1 | `shared_id` | `uint32` |  |

### SharedRemoveItemResponse

<a id="sharedremoveitemresponse"></a>
**`SharedRemoveItemResponse`** — empty message

</details>

## Enums

### LoginResponseStatus

<a id="loginresponsestatus"></a>

| # | value |
|---|---|
| 0 | `LOGIN_RESPONSE_STATUS_UNKNOWN` |
| 1 | `LOGIN_RESPONSE_STATUS_AUTHENTICATED` |
| 2 | `LOGIN_RESPONSE_STATUS_INVALID_USER` |
| 3 | `LOGIN_RESPONSE_STATUS_INVALID_PASS` |

### SettingsResult

<a id="settingsresult"></a>

| # | value |
|---|---|
| 0 | `SETTINGS_RESULT_UNKNOWN` |
| 1 | `SETTINGS_RESULT_PASSWORD_CHANGED` |
| 2 | `SETTINGS_RESULT_EMAIL_CHANGED` |
| 3 | `SETTINGS_RESULT_INVALID_CURRENT_PASSWORD` |
| 4 | `SETTINGS_RESULT_INVALID_EMAIL` |
| 5 | `SETTINGS_RESULT_EMAIL_UNAVAILABLE` |
| 6 | `SETTINGS_RESULT_SPAM_REPORT` |

### RemoveAccountStatus

<a id="removeaccountstatus"></a>

| # | value |
|---|---|
| 0 | `REMOVE_ACCOUNT_STATUS_UNKNOWN` |
| 1 | `REMOVE_ACCOUNT_STATUS_VALID_PASSWORD_REQUIRED` |
| 2 | `REMOVE_ACCOUNT_STATUS_IN_PROGRESS` |
| 3 | `REMOVE_ACCOUNT_STATUS_FINISHED` |

### SignupStatus

<a id="signupstatus"></a>

| # | value |
|---|---|
| 0 | `SIGNUP_STATUS_UNKNOWN` |
| 1 | `SIGNUP_STATUS_SUCCESS` |
| 2 | `SIGNUP_STATUS_USERNAME_INVALID` |
| 3 | `SIGNUP_STATUS_USERNAME_TAKEN` |
| 4 | `SIGNUP_STATUS_SPAM_EMAIL` |

### SendingProgress

<a id="sendingprogress"></a>

| # | value |
|---|---|
| 0 | `SENDING_PROGRESS_UNKNOWN` |
| 1 | `SENDING_PROGRESS_SENDING` |
| 2 | `SENDING_PROGRESS_DELIVERED` |
| 3 | `SENDING_PROGRESS_SPAM` |
| 4 | `SENDING_PROGRESS_QUOTA` |
| 5 | `SENDING_PROGRESS_OTHER_DELAY` |
| 6 | `SENDING_PROGRESS_FAILED` |

### SendResetEmailResult

<a id="sendresetemailresult"></a>

| # | value |
|---|---|
| 0 | `SEND_RESET_EMAIL_RESULT_UNKNOWN` |
| 1 | `SEND_RESET_EMAIL_RESULT_THROTTLED` |
| 2 | `SEND_RESET_EMAIL_RESULT_INVALID_EMAIL` |
| 4 | `SEND_RESET_EMAIL_RESULT_SUCCESS` |

### SetNewPasswordResult

<a id="setnewpasswordresult"></a>

| # | value |
|---|---|
| 0 | `SET_NEW_PASSWORD_RESULT_UNKNOWN` |
| 1 | `SET_NEW_PASSWORD_RESULT_INVALID_TOKEN` |
| 2 | `SET_NEW_PASSWORD_RESULT_SUCCESS` |

### DeckShareState

<a id="decksharestate"></a>

| # | value |
|---|---|
| 0 | `DECK_SHARE_STATE_NO_ACTIVE_SHARE` |
| 1 | `DECK_SHARE_STATE_WAITING` |
| 2 | `DECK_SHARE_STATE_IN_PROGRESS` |
| 3 | `DECK_SHARE_STATE_SUCCESS` |
| 4 | `DECK_SHARE_STATE_TOO_LARGE` |
| 5 | `DECK_SHARE_STATE_UNKNOWN_ERROR` |

### ClearReviewsMode

<a id="clearreviewsmode"></a>

| # | value |
|---|---|
| 0 | `CLEAR_REVIEWS_MODE_UNKNOWN` |
| 1 | `CLEAR_REVIEWS_MODE_ALL_REVIEWS_BY_USER` |
| 2 | `CLEAR_REVIEWS_MODE_ALL_REVIEWS_ON_DECKS_OF_USER` |

### EmailStatusAction

<a id="emailstatusaction"></a>

| # | value |
|---|---|
| 0 | `EMAIL_STATUS_ACTION_VIEW` |
| 1 | `EMAIL_STATUS_ACTION_SEND_EMAIL` |
| 2 | `EMAIL_STATUS_ACTION_REMOVE_SPAM_BLOCK` |

### UserUploadStatus

<a id="useruploadstatus"></a>

| # | value |
|---|---|
| 0 | `USER_UPLOAD_STATUS_UNSPECIFIED` |
| 1 | `USER_UPLOAD_STATUS_NO_USER` |
| 2 | `USER_UPLOAD_STATUS_TOO_NEW` |
| 3 | `USER_UPLOAD_STATUS_CAN_UPLOAD` |

## Notes & gotchas

* **`403`** means *no/expired cookie for this host*. `404` almost always means *wrong host*.
* On successful sign-in, `POST https://ankiweb.net/svc/account/login` returns a token.
  URL-encode it as the `t` query parameter and start the navigation with
  `GET https://ankiuser.net/account/ankiuser-login?t=<token>`, not on `ankiweb.net`.
  Follow the server's redirects and keep each session cookie scoped to its issuing host.
* `study-cards` is stateful. Request `{}` and keep the first card as current and the
  second (if any) as the prefetched next card. An empty initial queue has nothing to rate.
* When rating the current card, send its `nextStates.current` and the matching
  `again`, `hard`, `good`, or `easy` state (buttons 1–4). Set `nextCardId` to the
  prefetched card's id, or omit it if there is no prefetched card. The web reviewer
  promotes the **cached card object**: its faces, button labels and scheduling states
  come from that object, not the rating reply.
* The reply updates the counts and replenishes the prefetch slot. Use the second reply
  card if the first echoes the promoted id, otherwise use the first. If that slot
  is empty, there is no follower; a promoted card is still current. With no card to
  promote, the web reviewer goes to the finished page and still submits the last rating.
* Wait for the previous rating request before submitting the next. If a rating's
  outcome is uncertain, reopen the queue instead of replaying the write: a missing
  or unusable reply does not prove the server rejected it.
* Deck and shared-item ids are **snowflake-ish int64s** ( `1.7e12`), not small ints —
  keep them as `bigint` in JS.
* Shared-library listing endpoints are GET with query params (`search`, `sort`), and
  `item-info` takes `sharedId`. Missing params produce a plain-text 400 like
  `Failed to deserialize query string: missing field \`sharedId\``.
