// Vue-owned transport. Read only until cross-client write and offline tests pass.
const idPattern=/^[a-z0-9]{15}$/i;
export class PocketBaseRead {
  constructor({baseUrl,session,fetcher=globalThis.fetch}){
    const url=new URL(baseUrl);
    if(url.protocol!=='https:'&&!(url.protocol==='http:'&&['localhost','127.0.0.1'].includes(url.hostname)))throw Error('HTTPS required');
    if(url.username||url.password||url.search||url.hash)throw Error('Invalid server URL');
    this.base=url.href.replace(/\/$/,'');
    if(!idPattern.test(session?.id??'')||typeof session?.token!=='string'||!session.token.trim())throw Error('Authenticated profiles session required');
    this.session={id:session.id,token:session.token};
    this.fetcher=fetcher;
  }
  async row(collection,id){
    if(!['plans','records'].includes(collection)||!idPattern.test(id))throw Error('Invalid collection or PocketBase system id');
    const res=await this.fetcher(this.base+'/api/collections/'+collection+'/records/'+id,{method:'GET',headers:{Authorization:this.session.token,Accept:'application/json'},cache:'no-store',redirect:'error'});
    if(!res.ok)throw Error('PocketBase HTTP '+res.status);
    const row=await res.json();
    if(row.id!==id||row.user_id!==this.session.id)throw Error('Owner or system id mismatch');
    return row;
  }
}
