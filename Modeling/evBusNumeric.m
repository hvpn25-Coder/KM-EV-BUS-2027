function A = evBusNumeric(value,key)
% Parse numeric Excel values without evaluating expressions.
    if isnumeric(value)
        validateattributes(value,{'double'},{'real','finite','nonempty'},'Parameter',key)
        A = value;
        return
    end
    txt = strtrim(char(string(value)));
    if startsWith(txt,'cat')
        body = regexp(txt,'^cat\s*\(\s*3\s*,\s*(\[.*\])\s*\)$','tokens','once');
        assert(~isempty(body),'Use cat(3, [page], [page], ...) for %s.',key)
        pages = regexp(body{1}(2:end-1),'\]\s*,\s*\[','split');
        for k = 1:numel(pages)
            page = numericPage(['[' pages{k} ']'],key);
            if k==1, A = zeros(size(page,1),size(page,2),numel(pages)); end
            assert(isequal(size(page),size(A(:,:,1))),'Unequal page sizes in %s.',key)
            A(:,:,k) = page;
        end
    else
        A = numericPage(txt,key);
    end
end

function A = numericPage(txt,key)
    assert(startsWith(txt,'[') && endsWith(txt,']'),'Enclose %s in square brackets.',key)
    rows = regexp(txt(2:end-1),';','split');
    for i = 1:numel(rows)
        tokens = regexp(strtrim(rows{i}),'[,\s]+','split');
        nums = str2double(tokens);
        assert(isreal(nums) && all(isfinite(nums)),'Invalid numbers in %s row %d.',key,i)
        if i==1, A = zeros(numel(rows),numel(nums)); end
        assert(numel(nums)==size(A,2),'Unequal row widths in %s row %d.',key,i)
        A(i,:) = nums;
    end
end

