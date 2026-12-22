import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(CryptoKit)
import CryptoKit
#endif
// Deskline Swift SDK.

// Warning: never embed a secret key in a shipped app. Call Deskline
// from your server, or use a read-only scoped key where acceptable.
public struct DesklineError: Error {
 public let status:Int; public let code:String; public let message:String
 public let fix:String; public let guideUrl:String; public let requestId:String?
}
public final class DesklineClient {
 public static let version="0.1.0"
 public static let recordTypes=["customers","items","invoices","payments","vendors","bills","bill-payments","accounts","classes","terms","estimates","sales-orders","sales-receipts","credit-memos","purchase-orders","employees","customer-types","vendor-types","job-types","sales-reps","sales-tax-codes","payment-methods","ship-methods","currencies","price-levels","checks","deposits","journal-entries","transfers","vendor-credits","item-receipts","other-names","customer-messages","vehicles","date-driven-terms","credit-card-charges","credit-card-credits","charges","time-trackings","sales-tax-payment-checks","bill-payment-credit-cards","ar-refund-credit-cards","vehicle-mileages","inventory-adjustments","build-assemblies","inventory-transfers","liability-adjustments","ytd-adjustments","billing-rates","payroll-wage-items","payroll-non-wage-items","inventory-sites","inventory-site-locations","unit-of-measure-sets","workers-comp-codes","to-dos","company","host","preferences","special-accounts","item-sites","deleted-lists","deleted-transactions"]
 public static let reportTypes=["profit-and-loss","balance-sheet","trial-balance","general-ledger","ar-aging","ap-aging","sales-by-customer","sales-by-item","purchases-by-vendor","purchases-by-account","inventory-valuation","inventory-stock-status","job-profitability","budget-vs-actual","open-sales-orders","open-purchase-orders","profit-and-loss-by-class","profit-and-loss-by-month","profit-and-loss-by-quarter","profit-and-loss-by-year","cash-flow-summary","cash-flow-by-month","cash-flow-by-account","general-ledger-by-account","income-by-account","expenses-by-account","expenses-by-vendor","expenses-by-class","sales-summary","sales-by-class","sales-by-sales-rep","sales-by-customer-type","sales-by-payment-method","sales-by-terms","sales-by-month","sales-by-item-type","customer-sales-detail","open-invoices","overdue-invoices","ar-aging-detail","customer-balance-summary","customer-ledger","payments-received-by-customer","payments-received-by-method","unapplied-payments","open-credit-memos","purchases-summary","purchases-by-item","purchases-by-class","purchases-by-terms","purchases-by-month","purchases-by-vendor-type","open-bills","overdue-bills","ap-aging-detail","vendor-balance-summary","vendor-ledger","bill-payments-by-method","unapplied-bill-payments","open-vendor-credits","purchase-orders-by-item","item-receipts-by-vendor","inventory-by-item-type","inventory-by-account","inventory-negative-stock","inventory-missing-cost","inventory-sales-velocity","item-margin-summary","job-profitability-by-job-type","job-estimates-vs-actuals","job-cost-summary","budget-vs-actual-by-month","budget-vs-actual-by-account","budget-vs-actual-by-class","sales-tax-summary","sales-tax-by-code","sales-tax-by-customer","payroll-summary-derived","transaction-list","transaction-list-by-type","transaction-list-by-status","transaction-list-by-month","voided-transactions","deposits-by-account","journal-entries-by-account","transfers-by-account","estimates-by-customer","sales-orders-by-customer","account-listing","item-listing"]
 private let base:String; private let key:String; public var maxRetries=2
 public init(baseUrl:String,apiKey:String) { base=baseUrl.hasSuffix("/") ? String(baseUrl.dropLast()) : baseUrl; key=apiKey }
 private func enc(_ s:String)->String { s.addingPercentEncoding(withAllowedCharacters:.alphanumerics.union(CharacterSet(charactersIn:"-_.~"))) ?? s }
 private func doRequest(_ method:String,_ path:String,query:[String:Any]=[:],body:[String:Any]?=nil,idem:String?=nil,disable:Bool=false) async throws -> Data {
  let k=method=="GET" ? nil : (idem ?? (disable ? nil : UUID().uuidString))
  let safe=method=="GET" || k != nil
  var comps=URLComponents(string:base+path)!
  let items=query.filter{!($0.value is NSNull)}.map{URLQueryItem(name:$0.key,value:"\($0.value)")}
  if !items.isEmpty { comps.queryItems=items }
  for attempt in 0...maxRetries {
   var req=URLRequest(url:comps.url!); req.httpMethod=method
   req.setValue("Bearer \(key)",forHTTPHeaderField:"Authorization")
   req.setValue("application/json",forHTTPHeaderField:"Content-Type")
   req.setValue("deskline-swift/\(Self.version)",forHTTPHeaderField:"User-Agent")
   if let k { req.setValue(k,forHTTPHeaderField:"Idempotency-Key") }
   if let body { req.httpBody=try JSONSerialization.data(withJSONObject:body) }
   let (data,resp)=try await URLSession.shared.data(for:req)
   let status=(resp as? HTTPURLResponse)?.statusCode ?? 0
   if safe && attempt<maxRetries && [429,502,503,504].contains(status) { try await Task.sleep(nanoseconds:UInt64(250_000_000*(1<<attempt))); continue }
   if status>=400 {
    let obj=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any]
    let e:[String:Any]=obj?["error"] as? [String:Any] ?? [:]
    let details:[String:Any]=e["details"] as? [String:Any] ?? [:]
    throw DesklineError(status:status,code:e["code"] as? String ?? "UNKNOWN_ERROR",message:e["message"] as? String ?? "Deskline request failed.",fix:e["fix"] as? String ?? "",guideUrl:e["guideUrl"] as? String ?? "",requestId:details["requestId"] as? String)
   }
   return data
  }
  throw DesklineError(status:0,code:"TRANSPORT_ERROR",message:"unreachable",fix:"",guideUrl:"",requestId:nil)
 }
 public func request(_ method:String,_ path:String,query:[String:Any]=[:],body:[String:Any]?=nil,disableIdempotency:Bool=false) async throws -> [String:Any] {
  let data=try await doRequest(method,path,query:query,body:body,disable:disableIdempotency)
  return ((try? JSONSerialization.jsonObject(with:data)) as? [String:Any]) ?? [:]
 }
 public func requestText(_ method:String,_ path:String,query:[String:Any]=[:]) async throws -> String {
  String(data:try await doRequest(method,path,query:query),encoding:.utf8) ?? ""
 }
 public func listRecords(_ conn:String,_ type:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(conn))/\(type)",query:opts) }
 public func getRecord(_ conn:String,_ type:String,_ id:String) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(conn))/\(type)/\(enc(id))") }
 public func createRecord(_ conn:String,_ type:String,_ input:[String:Any]) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(conn))/\(type)",body:input) }
 public func updateRecord(_ conn:String,_ type:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await request("PATCH","/v1/connections/\(enc(conn))/\(type)/\(enc(id))",body:input) }
 public func voidRecord(_ conn:String,_ type:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(conn))/\(type)/\(enc(id))/void",body:["editSequence":edit,"confirm":true]) }
 public func deleteRecord(_ conn:String,_ type:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await request("DELETE","/v1/connections/\(enc(conn))/\(type)/\(enc(id))",body:["editSequence":edit,"confirm":true]) }
 public func listAllRecords(_ conn:String,_ type:String,opts:[String:Any]=[:]) async throws -> [[String:Any]] {
  var out:[[String:Any]]=[]; var o=opts
  while true { let page=try await listRecords(conn,type,opts:o); let data=page["data"] as? [[String:Any]] ?? []; out+=data
   guard let next=page["nextCursor"] as? String,!data.isEmpty else { break }; o["cursor"]=next }
  return out
 }
 public func setCustomFields(_ conn:String,_ type:String,_ id:String,_ fields:[String:String]) async throws -> [String:Any] {
  let cur=try await getRecord(conn,type,id); let d=cur["data"] as? [String:Any] ?? [:]
  var merged=d["customFields"] as? [String:Any] ?? [:]; for (k,v) in fields { merged[k]=v }
  return try await updateRecord(conn,type,id,["customFields":merged,"editSequence":d["editSequence"] ?? ""])
 }
 public func rawQbxml(_ conn:String,_ body:[String:Any]) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(conn))/raw-qbxml",body:body,disableIdempotency:true) }
 public func batch(_ conn:String,_ operations:[[String:Any]],preview:Bool=false) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(conn))/batch",body:["operations":operations,"preview":preview]) }
 public static func verifyWebhookSignature(secret:String,rawBody:String,header:String?,tolerance:Int=300)->Bool {
  #if canImport(CryptoKit)
  guard !secret.isEmpty,let header else { return false }
  var parts:[String:String]=[:]
  for p in header.split(separator:",") { let kv=p.split(separator:"=",maxSplits:1); if kv.count==2 { parts[String(kv[0]).trimmingCharacters(in:.whitespaces)]=String(kv[1]).trimmingCharacters(in:.whitespaces) } }
  guard let ts=Int(parts["t"] ?? ""),let sig=parts["v1"] else { return false }
  if abs(Int(Date().timeIntervalSince1970)-ts)>tolerance { return false }
  let mac=HMAC<SHA256>.authenticationCode(for:Data("\(ts).\(rawBody)".utf8),using:SymmetricKey(data:Data(secret.utf8)))
  return mac.map{String(format:"%02x",$0)}.joined()==sig
  #else
  return false
  #endif
 }
 public func listCustomers(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"customers",opts:opts) }
 public func getCustomer(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"customers",id) }
 public func createCustomer(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"customers",input) }
 public func updateCustomer(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"customers",id,input) }
 public func listItems(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"items",opts:opts) }
 public func getItem(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"items",id) }
 public func createItem(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"items",input) }
 public func updateItem(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"items",id,input) }
 public func listInvoices(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"invoices",opts:opts) }
 public func getInvoice(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"invoices",id) }
 public func createInvoice(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"invoices",input) }
 public func updateInvoice(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"invoices",id,input) }
 public func voidInvoice(_ conn:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await voidRecord(conn,"invoices",id,edit) }
 public func listPayments(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"payments",opts:opts) }
 public func getPayment(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"payments",id) }
 public func createPayment(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"payments",input) }
 public func updatePayment(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"payments",id,input) }
 public func voidPayment(_ conn:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await voidRecord(conn,"payments",id,edit) }
 public func listVendors(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"vendors",opts:opts) }
 public func getVendor(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"vendors",id) }
 public func createVendor(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"vendors",input) }
 public func updateVendor(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"vendors",id,input) }
 public func listBills(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"bills",opts:opts) }
 public func getBill(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"bills",id) }
 public func createBill(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"bills",input) }
 public func updateBill(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"bills",id,input) }
 public func voidBill(_ conn:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await voidRecord(conn,"bills",id,edit) }
 public func listBillPayments(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"bill-payments",opts:opts) }
 public func getBillPayment(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"bill-payments",id) }
 public func createBillPayment(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"bill-payments",input) }
 public func updateBillPayment(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"bill-payments",id,input) }
 public func voidBillPayment(_ conn:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await voidRecord(conn,"bill-payments",id,edit) }
 public func listAccounts(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"accounts",opts:opts) }
 public func getAccount(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"accounts",id) }
 public func createAccount(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"accounts",input) }
 public func updateAccount(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"accounts",id,input) }
 public func listClasses(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"classes",opts:opts) }
 public func getClass(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"classes",id) }
 public func createClass(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"classes",input) }
 public func updateClass(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"classes",id,input) }
 public func listTerms(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"terms",opts:opts) }
 public func getTerms(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"terms",id) }
 public func createTerms(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"terms",input) }
 public func updateTerms(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"terms",id,input) }
 public func listEstimates(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"estimates",opts:opts) }
 public func getEstimate(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"estimates",id) }
 public func createEstimate(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"estimates",input) }
 public func updateEstimate(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"estimates",id,input) }
 public func listSalesOrders(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"sales-orders",opts:opts) }
 public func getSalesOrder(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"sales-orders",id) }
 public func createSalesOrder(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"sales-orders",input) }
 public func updateSalesOrder(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"sales-orders",id,input) }
 public func listSalesReceipts(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"sales-receipts",opts:opts) }
 public func getSalesReceipt(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"sales-receipts",id) }
 public func createSalesReceipt(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"sales-receipts",input) }
 public func updateSalesReceipt(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"sales-receipts",id,input) }
 public func voidSalesReceipt(_ conn:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await voidRecord(conn,"sales-receipts",id,edit) }
 public func listCreditMemos(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"credit-memos",opts:opts) }
 public func getCreditMemo(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"credit-memos",id) }
 public func createCreditMemo(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"credit-memos",input) }
 public func updateCreditMemo(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"credit-memos",id,input) }
 public func voidCreditMemo(_ conn:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await voidRecord(conn,"credit-memos",id,edit) }
 public func listPurchaseOrders(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"purchase-orders",opts:opts) }
 public func getPurchaseOrder(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"purchase-orders",id) }
 public func createPurchaseOrder(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"purchase-orders",input) }
 public func updatePurchaseOrder(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"purchase-orders",id,input) }
 public func listEmployees(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"employees",opts:opts) }
 public func getEmployee(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"employees",id) }
 public func createEmployee(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"employees",input) }
 public func updateEmployee(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"employees",id,input) }
 public func listCustomerTypes(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"customer-types",opts:opts) }
 public func getCustomerType(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"customer-types",id) }
 public func createCustomerType(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"customer-types",input) }
 public func updateCustomerType(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"customer-types",id,input) }
 public func listVendorTypes(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"vendor-types",opts:opts) }
 public func getVendorType(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"vendor-types",id) }
 public func createVendorType(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"vendor-types",input) }
 public func updateVendorType(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"vendor-types",id,input) }
 public func listJobTypes(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"job-types",opts:opts) }
 public func getJobType(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"job-types",id) }
 public func createJobType(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"job-types",input) }
 public func updateJobType(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"job-types",id,input) }
 public func listSalesReps(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"sales-reps",opts:opts) }
 public func getSalesRep(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"sales-reps",id) }
 public func createSalesRep(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"sales-reps",input) }
 public func updateSalesRep(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"sales-reps",id,input) }
 public func listSalesTaxCodes(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"sales-tax-codes",opts:opts) }
 public func getSalesTaxCode(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"sales-tax-codes",id) }
 public func createSalesTaxCode(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"sales-tax-codes",input) }
 public func updateSalesTaxCode(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"sales-tax-codes",id,input) }
 public func listPaymentMethods(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"payment-methods",opts:opts) }
 public func getPaymentMethod(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"payment-methods",id) }
 public func createPaymentMethod(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"payment-methods",input) }
 public func updatePaymentMethod(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"payment-methods",id,input) }
 public func listShipMethods(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"ship-methods",opts:opts) }
 public func getShipMethod(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"ship-methods",id) }
 public func createShipMethod(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"ship-methods",input) }
 public func updateShipMethod(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"ship-methods",id,input) }
 public func listCurrencies(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"currencies",opts:opts) }
 public func getCurrency(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"currencies",id) }
 public func createCurrency(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"currencies",input) }
 public func updateCurrency(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"currencies",id,input) }
 public func listPriceLevels(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"price-levels",opts:opts) }
 public func getPriceLevel(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"price-levels",id) }
 public func createPriceLevel(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"price-levels",input) }
 public func updatePriceLevel(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"price-levels",id,input) }
 public func listChecks(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"checks",opts:opts) }
 public func getCheck(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"checks",id) }
 public func createCheck(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"checks",input) }
 public func updateCheck(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"checks",id,input) }
 public func voidCheck(_ conn:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await voidRecord(conn,"checks",id,edit) }
 public func listDeposits(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"deposits",opts:opts) }
 public func getDeposit(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"deposits",id) }
 public func createDeposit(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"deposits",input) }
 public func updateDeposit(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"deposits",id,input) }
 public func voidDeposit(_ conn:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await voidRecord(conn,"deposits",id,edit) }
 public func listJournalEntries(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"journal-entries",opts:opts) }
 public func getJournalEntry(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"journal-entries",id) }
 public func createJournalEntry(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"journal-entries",input) }
 public func updateJournalEntry(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"journal-entries",id,input) }
 public func voidJournalEntry(_ conn:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await voidRecord(conn,"journal-entries",id,edit) }
 public func listTransfers(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"transfers",opts:opts) }
 public func getTransfer(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"transfers",id) }
 public func createTransfer(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"transfers",input) }
 public func updateTransfer(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"transfers",id,input) }
 public func voidTransfer(_ conn:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await voidRecord(conn,"transfers",id,edit) }
 public func listVendorCredits(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"vendor-credits",opts:opts) }
 public func getVendorCredit(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"vendor-credits",id) }
 public func createVendorCredit(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"vendor-credits",input) }
 public func updateVendorCredit(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"vendor-credits",id,input) }
 public func voidVendorCredit(_ conn:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await voidRecord(conn,"vendor-credits",id,edit) }
 public func listItemReceipts(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"item-receipts",opts:opts) }
 public func getItemReceipt(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"item-receipts",id) }
 public func createItemReceipt(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"item-receipts",input) }
 public func updateItemReceipt(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"item-receipts",id,input) }
 public func voidItemReceipt(_ conn:String,_ id:String,_ edit:String) async throws -> [String:Any] { try await voidRecord(conn,"item-receipts",id,edit) }
 public func listOtherNames(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"other-names",opts:opts) }
 public func getOtherName(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"other-names",id) }
 public func createOtherName(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"other-names",input) }
 public func updateOtherName(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"other-names",id,input) }
 public func listCustomerMessages(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"customer-messages",opts:opts) }
 public func getCustomerMessage(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"customer-messages",id) }
 public func createCustomerMessage(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"customer-messages",input) }
 public func updateCustomerMessage(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"customer-messages",id,input) }
 public func listVehicles(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"vehicles",opts:opts) }
 public func getVehicle(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"vehicles",id) }
 public func createVehicle(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"vehicles",input) }
 public func updateVehicle(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"vehicles",id,input) }
 public func listDateDrivenTerms(_ conn:String,opts:[String:Any]=[:]) async throws -> [String:Any] { try await listRecords(conn,"date-driven-terms",opts:opts) }
 public func getDateDrivenTerms(_ conn:String,_ id:String) async throws -> [String:Any] { try await getRecord(conn,"date-driven-terms",id) }
 public func createDateDrivenTerms(_ conn:String,_ input:[String:Any]) async throws -> [String:Any] { try await createRecord(conn,"date-driven-terms",input) }
 public func updateDateDrivenTerms(_ conn:String,_ id:String,_ input:[String:Any]) async throws -> [String:Any] { try await updateRecord(conn,"date-driven-terms",id,input) }
 public func getConnectionStatus(_ connectionId:String) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/status") }
 public func getSyncSchedule(_ connectionId:String) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/sync-schedule") }
 public func setSyncSchedule(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("PATCH","/v1/connections/\(enc(connectionId))/sync-schedule",body:params) }
 public func previewWrite(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(connectionId))/preview",body:params) }
 public func getClosingDate(_ connectionId:String) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/closing-date") }
 public func setClosingDate(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("PATCH","/v1/connections/\(enc(connectionId))/closing-date",body:params) }
 public func getSchema(_ connectionId:String) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/schema") }
 public func listCustomFieldDefinitions(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/custom-field-definitions",query:params) }
 public func getCustomFieldDefinition(_ connectionId:String, _ definitionId:String) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/custom-field-definitions/\(enc(definitionId))") }
 public func createCustomFieldDefinition(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(connectionId))/custom-field-definitions",body:params) }
 public func updateCustomFieldDefinition(_ connectionId:String, _ definitionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("PATCH","/v1/connections/\(enc(connectionId))/custom-field-definitions/\(enc(definitionId))",body:params) }
 public func deleteCustomFieldDefinition(_ connectionId:String, _ definitionId:String) async throws -> [String:Any] { try await request("DELETE","/v1/connections/\(enc(connectionId))/custom-field-definitions/\(enc(definitionId))",body:["confirm":true]) }
 public func testConnection(_ connectionId:String) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(connectionId))/test",body:[:]) }
 public func resetMovedFile(_ connectionId:String) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(connectionId))/reset-file",body:[:]) }
 public func getChangeFeedSettings(_ connectionId:String) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/change-feed/settings") }
 public func setChangeFeedEnabled(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("PATCH","/v1/connections/\(enc(connectionId))/change-feed/settings",body:params) }
 public func listChanges(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/changes",query:params) }
 public func getEnterpriseConfig(_ organizationId:String) async throws -> [String:Any] { try await request("GET","/v1/organizations/\(enc(organizationId))/enterprise") }
 public func updateEnterpriseConfig(_ organizationId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("PATCH","/v1/organizations/\(enc(organizationId))/enterprise",body:params) }
 public func getEnterprisePacket(_ organizationId:String) async throws -> [String:Any] { try await request("GET","/v1/organizations/\(enc(organizationId))/enterprise/packet") }
 public func exportAuditLog(_ organizationId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/organizations/\(enc(organizationId))/audit-log/export",query:params) }
 public func exportAuditLogCsv(_ organizationId:String,params:[String:Any]=[:]) async throws -> String { try await requestText("GET","/v1/organizations/\(enc(organizationId))/audit-log/export",query:params) }
 public func updateMemberRole(_ organizationId:String, _ memberId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("PATCH","/v1/organizations/\(enc(organizationId))/members/\(enc(memberId))",body:params) }
 public func removeMember(_ organizationId:String, _ memberId:String) async throws -> [String:Any] { try await request("DELETE","/v1/organizations/\(enc(organizationId))/members/\(enc(memberId))") }
 public func listReports(_ connectionId:String) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/reports") }
 public func getReport(_ connectionId:String, _ reportType:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/reports/\(enc(reportType))",query:params) }
 public func exportReportCsv(_ connectionId:String, _ reportType:String,params:[String:Any]=[:]) async throws -> String { try await requestText("GET","/v1/connections/\(enc(connectionId))/reports/\(enc(reportType))",query:params) }
 public func listInventoryQuantities(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/inventory/quantities",query:params) }
 public func listInventorySites(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/inventory/sites",query:params) }
 public func listInventoryAssemblies(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/inventory/assemblies",query:params) }
 public func getInventoryAssembly(_ connectionId:String, _ assemblyId:String) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/inventory/assemblies/\(enc(assemblyId))") }
 public func listAttachments(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/attachments",query:params) }
 public func uploadAttachment(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(connectionId))/attachments",body:params) }
 public func getAttachment(_ connectionId:String, _ attachmentId:String) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/attachments/\(enc(attachmentId))") }
 public func downloadAttachment(_ connectionId:String, _ attachmentId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/attachments/\(enc(attachmentId))",query:params) }
 public func deleteAttachment(_ connectionId:String, _ attachmentId:String) async throws -> [String:Any] { try await request("DELETE","/v1/connections/\(enc(connectionId))/attachments/\(enc(attachmentId))",body:["confirm":true]) }
 public func listInventoryAdjustments(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/inventory/adjustments",query:params) }
 public func createInventoryAdjustment(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(connectionId))/inventory/adjustments",body:params) }
 public func listInventoryTransfers(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/inventory/transfers",query:params) }
 public func createInventoryTransfer(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(connectionId))/inventory/transfers",body:params) }
 public func listInventoryBuilds(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/inventory/builds",query:params) }
 public func createInventoryBuild(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(connectionId))/inventory/builds",body:params) }
 public func listInventorySerialLots(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/inventory/serial-lots",query:params) }
 public func createWebhookEndpoint(params:[String:Any]=[:]) async throws -> [String:Any] { try await request("POST","/v1/webhook-endpoints",body:params) }
 public func listWebhookEndpoints(params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/webhook-endpoints",query:params) }
 public func getWebhookEndpoint(_ endpointId:String) async throws -> [String:Any] { try await request("GET","/v1/webhook-endpoints/\(enc(endpointId))") }
 public func updateWebhookEndpoint(_ endpointId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("PATCH","/v1/webhook-endpoints/\(enc(endpointId))",body:params) }
 public func deleteWebhookEndpoint(_ endpointId:String) async throws -> [String:Any] { try await request("DELETE","/v1/webhook-endpoints/\(enc(endpointId))") }
 public func rotateWebhookSecret(_ endpointId:String) async throws -> [String:Any] { try await request("POST","/v1/webhook-endpoints/\(enc(endpointId))/rotate-secret",body:[:]) }
 public func sendWebhookTestEvent(_ endpointId:String) async throws -> [String:Any] { try await request("POST","/v1/webhook-endpoints/\(enc(endpointId))/test",body:[:]) }
 public func listWebhookDeliveries(params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/webhook-deliveries",query:params) }
 public func retryWebhookDelivery(_ deliveryId:String) async throws -> [String:Any] { try await request("POST","/v1/webhook-deliveries/\(enc(deliveryId))/retry",body:[:]) }
 public func replayWebhookDelivery(_ deliveryId:String) async throws -> [String:Any] { try await request("POST","/v1/webhook-deliveries/\(enc(deliveryId))/replay",body:[:]) }
 public func listWebhookEvents(params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/webhook-events",query:params) }
 public func seedSample() async throws -> [String:Any] { try await request("POST","/v1/sample/seed",body:[:]) }
 public func resetSample() async throws -> [String:Any] { try await request("POST","/v1/sample/reset",body:[:]) }
 public func exportSample() async throws -> [String:Any] { try await request("GET","/v1/sample/export") }
 public func listSandboxFaults() async throws -> [String:Any] { try await request("GET","/v1/sample/faults") }
 public func activateSandboxFault(_ faultId:String) async throws -> [String:Any] { try await request("POST","/v1/sample/faults/\(enc(faultId))/activate",body:[:]) }
 public func clearSandboxFault() async throws -> [String:Any] { try await request("POST","/v1/sample/faults/clear",body:[:]) }
 public func getPlayground() async throws -> [String:Any] { try await request("GET","/v1/sample/playground") }
 public func runPlayground(params:[String:Any]=[:]) async throws -> [String:Any] { try await request("POST","/v1/sample/playground/run",body:params) }
 public func getStatus() async throws -> [String:Any] { try await request("GET","/v1/status") }
 public func getStatusHistory(params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/status/history",query:params) }
 public func getStatusLatency() async throws -> [String:Any] { try await request("GET","/v1/status/latency") }
 public func subscribeStatus(params:[String:Any]=[:]) async throws -> [String:Any] { try await request("POST","/v1/status/subscribe",body:params) }
 public func unsubscribeStatus(params:[String:Any]=[:]) async throws -> [String:Any] { try await request("POST","/v1/status/unsubscribe",body:params) }
 public func createApiKey(_ connectionId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("POST","/v1/connections/\(enc(connectionId))/api-keys",body:params) }
 public func listApiKeys(_ connectionId:String) async throws -> [String:Any] { try await request("GET","/v1/connections/\(enc(connectionId))/api-keys") }
 public func renameApiKey(_ connectionId:String, _ keyId:String,params:[String:Any]=[:]) async throws -> [String:Any] { try await request("PATCH","/v1/connections/\(enc(connectionId))/api-keys/\(enc(keyId))",body:params) }
 public func revokeApiKey(_ connectionId:String, _ keyId:String) async throws -> [String:Any] { try await request("DELETE","/v1/connections/\(enc(connectionId))/api-keys/\(enc(keyId))") }
 public func unifiedDispatch(_ input:[String:Any]) async throws -> [String:Any] { try await request("POST","/v1/platform/dispatch",body:input) }
 public func previewPlatformDispatch(_ input:[String:Any]) async throws -> [String:Any] { try await request("POST","/v1/platform/dispatch/preview",body:input) }
 public func createVaultSession(_ input:[String:Any]) async throws -> [String:Any] { try await request("POST","/v1/platform/vault/sessions",body:input) }
 public func getVaultSession(_ id:String) async throws -> [String:Any] { try await request("GET","/v1/platform/vault/sessions/\(enc(id))") }
 public func revokeVaultSession(_ id:String) async throws -> [String:Any] { try await request("POST","/v1/platform/vault/sessions/\(enc(id))/revoke",body:[:]) }
 public func previewPlatformMapping(_ record:[String:Any],_ mappings:[[String:Any]]) async throws -> [String:Any] { try await request("POST","/v1/platform/mappings/preview",body:["record":record,"mappings":mappings]) }
 public func savePlatformMappings(_ mappings:[[String:Any]]) async throws -> [String:Any] { try await request("PUT","/v1/platform/mappings",body:["mappings":mappings]) }
 public func listPlatformScopes() async throws -> [String:Any] { try await request("GET","/v1/platform/scopes") }
 public func savePlatformScopes(_ scopes:[String]) async throws -> [String:Any] { try await request("PUT","/v1/platform/scopes",body:["scopes":scopes]) }
 public func listPlatformLogs(_ params:[String:Any]=[:]) async throws -> [String:Any] { try await request("GET","/v1/platform/logs",query:params) }
 public func exportPlatformLogsCsv(_ limit:Int?=nil) async throws -> String { var q:[String:Any]=["format":"csv"]; if let limit { q["limit"]=limit }; return try await requestText("GET","/v1/platform/logs/export",query:q) }
}
