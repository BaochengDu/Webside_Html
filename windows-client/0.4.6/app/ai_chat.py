"""Local/remote AI chat record reconciliation for the native client."""
from service import ServiceError


def normalized(rows, recovering=False):
    if not isinstance(rows,list):return []
    result=[]
    for row in rows:
        if not (isinstance(row,dict) and isinstance(row.get('id'),str)
                and isinstance(row.get('body'),str) and isinstance(row.get('created_at'),str)):
            continue
        clean={k:row[k] for k in ('id','body','created_at')}
        clean['mine']=bool(row.get('mine'))
        delivery=row.get('delivery')
        if clean['mine'] and delivery in ('sending','failed'):
            clean['delivery']='failed' if recovering else delivery
        if not clean['mine'] and isinstance(row.get('voice'),dict):
            clean['voice']=row['voice']
        if clean['mine'] and row.get('voice_trigger') in ('egg','requested'):
            clean['voice_trigger']=row['voice_trigger']
        result.append(clean)
    return result

def context(rows,target):
    ready=[]
    for row in rows:
        if row['id']==target:break
        if not row.get('delivery') and not row.get('voice'):
            ready.append({'role':'user' if row.get('mine') else 'assistant','content':row['body']})
    return ready[-6:]

def model_reply(request,peer,question,history):
    if peer=='support':
        response=request('/api/site-help',body={'question':question,'history':history,'page':'潼Chat Windows'})
        answer=response.get('answer') if isinstance(response,dict) else None
    else:
        response=request('/api/deepseek-avatar',body={'messages':history+[{'role':'user','content':question}]})
        answer=None
        if isinstance(response,dict):
            answer=response.get('reply') or response.get('answer') or response.get('text')
            if not answer and response.get('choices'):
                try:answer=response['choices'][0]['message']['content']
                except (IndexError,KeyError,TypeError):pass
    if not isinstance(answer,str) or not answer.strip():raise ServiceError('AI 暂时没有回复。')
    return answer.strip()

def merge_history(local, remote, order):
    rows={r['id']:r for r in normalized(remote)}
    rows.update((r['id'],r) for r in local)
    return sorted(rows.values(),key=order)
