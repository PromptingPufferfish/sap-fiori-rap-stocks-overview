@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Stock'
define root view entity ZST_R_Stock
  as select from zst_stock
{
      @EndUserText.label: 'UUID'
  key stock_uuid            as StockUUID,
      @EndUserText.label: 'ISIN'
      isin              as ISIN,
      @EndUserText.label: 'Stock name'
      description           as Description,
      @EndUserText.label: 'Price (EUR)'
      price_eur as PriceEUR,
      @EndUserText.label: 'Lower limit (EUR)'
      lower_eur             as LowerEUR,
      @EndUserText.label: 'Upper limit (EUR)'
      upper_eur             as UpperEUR,
      @EndUserText.label: 'Price status'
      price_status          as PriceStatus,
      @EndUserText.label: 'Price criticality'
      price_criticality     as PriceCriticality,
      @EndUserText.label: 'Market / quote time (UTC)'
      quote_info as QuoteInfo,
      @EndUserText.label: 'Created By'
      @Semantics.user.createdBy: true
      created_by            as CreatedBy,
      @EndUserText.label: 'Created At'
      @Semantics.systemDateTime.createdAt: true
      created_at            as CreatedAt,
      @EndUserText.label: 'Changed By'
      @Semantics.user.lastChangedBy: true
      last_changed_by       as LastChangedBy,
      @EndUserText.label: 'Changed At'
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at       as LastChangedAt,
      @EndUserText.label: 'Local Changed At'
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt
}
