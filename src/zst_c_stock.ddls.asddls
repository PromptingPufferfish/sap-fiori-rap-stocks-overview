@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Stock (projection)'
@Metadata.allowExtensions: true
@Search.searchable: true
define root view entity ZST_C_Stock
  provider contract transactional_query
  as projection on ZST_R_Stock
{
  key StockUUID,
      @Search.defaultSearchElement: true
      ISIN,
      @Search.defaultSearchElement: true
      Description,
      PriceEUR,
      LowerEUR,
      UpperEUR,
      PriceStatus,
      PriceCriticality,
      QuoteInfo,
      CreatedBy,
      CreatedAt,
      LastChangedBy,
      LastChangedAt,
      LocalLastChangedAt
}
