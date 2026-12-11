// Independent IntraWeb transport. No production mutation methods.
function validId(value){return typeof value==='string'&&/^[a-z0-9]{15}$/i.test(value);}
export function createPocketBaseReader(baseUrl,session,transport=globalThis.fetch){
  const origin=new URL(baseUrl);
  const local=origin.protocol==='http:'&&['localhost','127.0.0.1'].includes(origin.hostname);
  if((origin.protocol!=='https:'&&!local)||origin.username||origin.password||origin.search||origin.hash)throw new Error('Invalid or insecure server URL');
  if(!validId(session?.id)||typeof session.token!=='string'||session.token.trim()==='')throw new Error('Authenticated profiles session required');
  const owner=session.id,authorization=session.token,base=origin.href.replace(/\/$/,'');
  async function get(collection,id){
    if(collection!=='plans'&&collection!=='records')throw new Error('Unsupported collection');
    if(!validId(id))throw new Error('Expected PocketBase system id');
    const response=await transport(base+'/api/collections/'+collection+'/records/'+id,{method:'GET',headers:{Authorization:authorization,Accept:'application/json'},cache:'no-store',redirect:'error'});
    if(!response.ok)throw new Error('PocketBase HTTP '+response.status);
    const result=await response.json();
    if(result.user_id!==owner||result.id!==id)throw new Error('Owner or system id mismatch');
    return result;
  }
  return Object.freeze({get});
}
