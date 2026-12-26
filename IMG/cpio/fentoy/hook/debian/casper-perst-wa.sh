
find_cow_device() {
    tgt_pers_label="${1}"
    fentoy_pers_label=""
    fentoy_pers_dev=""
    
    if [ -f /fentoy/fentoy_persistent_label -a -f /fentoy/fentoy_persistent_dev ]; then
        fentoy_pers_label=$(cat /fentoy/fentoy_persistent_label)
        fentoy_pers_dev=$(cat /fentoy/fentoy_persistent_dev)        
    fi

    if [ "$tgt_pers_label" = "$fentoy_pers_label" ]; then
        echo "$fentoy_pers_dev"
    else
        find_cow_device_back "$@"
    fi    
}

find_cow_device_back() {
