import assert from 'node:assert/strict';

const project = 'demo-flutterchat';
const auth = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:';
const root = 'http://127.0.0.1:8182/v1/projects/' + project + '/databases/(default)/documents';
const password = 'Emulator-only123';
async function request(url, method, body, token, status = 200) {
  const response = await fetch(url, {
    method, headers: { 'Content-Type': 'application/json', ...(token && { Authorization: 'Bearer ' + token }) },
    body: body && JSON.stringify(body),
  });
  const data = await response.json();
  assert.equal(response.status, status, JSON.stringify(data.error || {}));
  return data;
}
async function register(name) {
  const email = name + '@example.test';
  await request(auth + 'signUp?key=test', 'POST', {email, password, returnSecureToken: true});
  return request(auth + 'signInWithPassword?key=test', 'POST', {email, password, returnSecureToken: true});
}
const a = await register('sender'), b = await register('recipient');
const outsider = await register('outsider');
await request(auth + 'signInWithPassword?key=test', 'POST', {email: a.email, password: 'wrong!'}, null, 400);
const str = stringValue => ({stringValue});
const ids = (...users) => ({arrayValue:{values: users.map(u => str(u.localId))}});
const send = (path, fields, token) => request(root + '/' + path, 'PATCH', {fields}, token);
const query = user => request(root + ':runQuery', 'POST', {structuredQuery:{
  from:[{collectionId:'conversations'}], where:{fieldFilter:{field:{fieldPath:'memberIds'},op:'ARRAY_CONTAINS',value:str(user.localId)}}
}}, user.idToken);
assert.ok(!(await query(a)).some(row => row.document));
await request(root + '/conversations/direct_pair', 'GET', null, a.idToken, 404);
await send('conversations/direct_pair', {memberIds:ids(a,b),createdBy:str(a.localId),type:str('direct')}, a.idToken);
assert.ok(!(await query(outsider)).some(row => row.document));
assert.ok((await query(b)).some(row => row.document));
const group = 'conversations/team';
const fields = {memberIds:ids(a),createdBy:str(a.localId),type:str('group'),inviteCode:str('TEAMTEST')};
await send(group, fields, a.idToken);
await send('inviteCodes/TEAMTEST', {createdBy:str(a.localId),conversationId:str('team')}, a.idToken);
await send(group, {...fields,memberIds:ids(a,b),joinCodeUsed:str('TEAMTEST')}, b.idToken);
for (const path of ['conversations/direct_pair', group]) {
  for (const kind of ['text','document','photo']) {
    const msg = path + '/messages/' + kind;
    await send(msg, {userId:str(a.localId),username:str('Sender'),text:str('Sample'),attachmentKind:str(kind)},a.idToken);
    assert.equal((await request(root + '/' + msg,'GET',null,b.idToken)).fields.text.stringValue,'Sample');
    await request(root + '/' + msg,'GET',null,outsider.idToken,403);
    if (kind !== 'text') {
      await send(msg + '/media/file',{bytes:{bytesValue:'AQID'}},a.idToken);
      assert.equal((await request(root + '/' + msg + '/media/file','GET',null,b.idToken)).fields.bytes.bytesValue,'AQID');
      await request(root + '/' + msg + '/media/file','GET',null,outsider.idToken,403);
    }
  }
}
console.log('Passed registration, login, incorrect password, inbox, direct chat, group invite and attachment round trips.');
