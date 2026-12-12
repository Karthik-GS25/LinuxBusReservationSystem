
#!/bin/bash

# BUS TICKET RESERVATION AND MANAGEMENT SYSTEM
# Compatible with Ubuntu, Linux and macOS

export TZ="Asia/Kolkata"
umask 077

touch buses.txt reservations.txt transactions.txt reports.txt

# Correct missing capacity in the original B102 sample record
if grep -q '^B102|Mysuru|Suburban Bus Stand|Bengaluru|Majestic|09:30|145|600|5|AC$' buses.txt
then
    sed -i.bak '/^B102|/s/|600|5|AC$/|600|5|40|AC/' buses.txt
fi

# ==========================================
# DISPLAY BUS TABLE
# ==========================================

bus_table()
{
    awk -F'|' '
    BEGIN {
        printf "%-7s %-12s %-14s %-8s %6s %9s %6s %-12s\n",
        "ID","SOURCE","DESTINATION","TIME","KM","FARE","SEATS","TYPE"
        print "--------------------------------------------------------------------------------"
    }
    {
        printf "%-7s %-12s %-14s %-8s %6d %9.2f %6d %-12s\n",
        $1,$2,$4,$6,$7,$8,$10,$11
    }
    END {
        print "--------------------------------------------------------------------------------"
        print "Total buses:",NR

        if(NR==0)
            print "No buses found"
    }'
}

display_buses()
{
    echo
    echo "================ AVAILABLE BUSES ================"
    bus_table < buses.txt
}

# ==========================================
# DISPLAY RESERVATION TABLE
# ==========================================

display_reservations()
{
    awk -F'|' '
    BEGIN {
        printf "%-7s %-6s %-20s %-4s %-8s %-12s %-14s %-12s %-5s %9s %-10s\n", "PNR", "BUS", "NAME", "AGE", "GENDER", "SOURCE", "DESTINATION", "DATE", "SEAT", "TOTAL", "STATUS"
        print "-------------------------------------------------------------------------------------------------------------------"
    }

    {
        printf "%-7s %-6s %-20s %-4s %-8s %-12s %-14s %-12s %-5s %9.2f %-10s\n", $1, $2, $3, $4, $5, $7, $9, $11, $14, $18, $19
    }

    END {
        print "-------------------------------------------------------------------------------------------------------------------"
        print "Total records:", NR

        if (NR == 0) {
            print "No reservations found"
        }
    }'
}

# ==========================================
# SEARCH BUS
# ==========================================

search_bus()
{
    echo
    echo "========== SEARCH BUS =========="
    echo "1. Search by source"
    echo "2. Search by destination"
    echo "3. Search by pickup bus stand"
    echo "4. Search by departure time"
    echo "5. Search by source and destination"
    echo "6. Search by maximum fare"
    echo "7. Search by drop-off bus stand"

    echo "Enter your choice:"
    read -r choice

    case $choice in

        1)
            echo "Enter source city:"
            read -r source

            awk -F'|' -v s="$source" \
            'tolower($2)==tolower(s)' buses.txt |
            bus_table
            ;;

        2)
            echo "Enter destination:"
            read -r destination

            awk -F'|' -v d="$destination" \
            'tolower($4)==tolower(d)' buses.txt |
            bus_table
            ;;

        3)
            echo "Enter pickup bus stand:"
            read -r stand

            awk -F'|' -v p="$stand" \
            'index(tolower($3),tolower(p))' buses.txt |
            bus_table
            ;;

        4)
            echo "Enter departure time (HH:MM):"
            read -r time

            awk -F'|' -v t="$time" \
            '$6==t' buses.txt |
            bus_table
            ;;

        5)
            echo "Enter source city:"
            read -r source

            echo "Enter destination city:"
            read -r destination

            awk -F'|' -v s="$source" -v d="$destination" \
            'tolower($2)==tolower(s) &&
             tolower($4)==tolower(d)' buses.txt |
            bus_table
            ;;

        6)
            echo "Enter maximum fare:"
            read -r amount

            if [[ "$amount" =~ ^[0-9]+$ ]]
            then
                awk -F'|' -v a="$amount" \
                '$8<=a' buses.txt |
                bus_table
            else
                echo "Invalid amount"
            fi
            ;;

        7)
            echo "Enter drop-off bus stand:"
            read -r stand

            awk -F'|' -v p="$stand" \
            'index(tolower($5),tolower(p))' buses.txt |
            bus_table
            ;;

        *)
            echo "Invalid choice"
            ;;
    esac
}

# ==========================================
# VALIDATE JOURNEY DATE
# ==========================================

valid_date()
{
    if [[ ! "$1" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]
    then
        return 1
    fi

    # Linux date validation
    checked=$(date -d "$1" +%F 2>/dev/null)

    # macOS date validation
    if [ -z "$checked" ]
    then
        checked=$(date -j -f "%Y-%m-%d" "$1" +%F 2>/dev/null)
    fi

    if [ "$checked" != "$1" ]
    then
        return 1
    fi

    today=$(date +%F)

    if [[ "$1" < "$today" ]]
    then
        return 1
    fi

    return 0
}

# ==========================================
# CHECK WHETHER BUS HAS ALREADY DEPARTED
# ==========================================

bus_departed()
{
    today=$(date +%F)
    currenttime=$(date +%H:%M)

    if [[ "$journey" < "$today" ]]
    then
        return 0
    fi

    if [ "$journey" = "$today" ]
    then
        if [[ "$time" < "$currenttime" ||
              "$time" == "$currenttime" ]]
        then
            return 0
        fi
    fi

    return 1
}

# ==========================================
# CALCULATE AVAILABLE SEATS
# ==========================================

calculate_seats()
{
    capacity=$(awk -F'|' -v id="$busid" \
    '$1==id {print $10}' buses.txt)

    booked=$(awk -F'|' -v id="$busid" -v d="$journey" '
    $2==id && $11==d && $19=="Confirmed" {
        count++
    }
    END {
        print count+0
    }' reservations.txt)

    available=$((capacity-booked))
}

# ==========================================
# CHECK SEAT AVAILABILITY
# ==========================================

check_availability()
{
    display_buses

    echo "Enter bus ID:"
    read -r busid

    if [[ ! "$busid" =~ ^B[0-9]+$ ]]
    then
        echo "Invalid bus ID"
        return
    fi

    if ! grep -q "^$busid|" buses.txt
    then
        echo "Bus not found"
        return
    fi

    echo "Enter journey date (YYYY-MM-DD):"
    read -r journey

    if ! valid_date "$journey"
    then
        echo "Invalid or past journey date"
        return
    fi

    calculate_seats

    time=$(awk -F'|' -v id="$busid" \
    '$1==id {print $6}' buses.txt)

    echo
    echo "========== SEAT AVAILABILITY =========="
    echo "Bus ID          : $busid"
    echo "Journey Date    : $journey"
    echo "Departure Time  : $time"
    echo "Total Seats     : $capacity"
    echo "Reserved Seats  : $booked"
    echo "Available Seats : $available"
    echo "======================================="

    if bus_departed
    then
        echo "Bus departure time has passed"
        echo "Booking is closed"
        return
    fi

    if [ "$available" -le 0 ]
    then
        echo "BUS IS FULLY BOOKED"
    else
        echo "Booking is open"
    fi

    echo
    echo "Seat status:"

    for ((i=1; i<=capacity; i++))
    do
        occupied=$(awk -F'|' -v id="$busid" \
        -v d="$journey" -v s="$i" '
        $2==id && $11==d &&
        $14==s && $19=="Confirmed" {
            count++
        }
        END {
            print count+0
        }' reservations.txt)

        if [ "$occupied" -eq 0 ]
        then
            printf "[%02d:FREE] " "$i"
        else
            printf "[%02d:BOOK] " "$i"
        fi

        if ((i%5==0))
        then
            echo
        fi
    done

    echo
}

# ==========================================
# BOOK TICKET
# ==========================================

book_ticket()
{
    display_buses

    echo "Enter bus ID:"
    read -r busid

    if [[ ! "$busid" =~ ^B[0-9]+$ ]]
    then
        echo "Invalid bus ID"
        return
    fi

    bus=$(grep "^$busid|" buses.txt)

    if [ -z "$bus" ]
    then
        echo "Bus not found"
        return
    fi

    echo "Enter journey date (YYYY-MM-DD):"
    read -r journey

    if ! valid_date "$journey"
    then
        echo "Invalid or past journey date"
        return
    fi

    # Extract bus details

    source=$(echo "$bus" | awk -F'|' '{print $2}')
    pickup=$(echo "$bus" | awk -F'|' '{print $3}')
    destination=$(echo "$bus" | awk -F'|' '{print $4}')
    drop=$(echo "$bus" | awk -F'|' '{print $5}')
    time=$(echo "$bus" | awk -F'|' '{print $6}')
    distance=$(echo "$bus" | awk -F'|' '{print $7}')
    fare=$(echo "$bus" | awk -F'|' '{print $8}')
    gst=$(echo "$bus" | awk -F'|' '{print $9}')

    # Check departure time

    if bus_departed
    then
        echo "Bus departure time has passed"
        return
    fi

    # Check seat availability

    calculate_seats

    if [ "$available" -le 0 ]
    then
        echo "Sorry! Bus is fully booked"
        return
    fi

    echo "Available seats: $available"

    # Passenger details

    echo "Enter passenger name:"
    read -r name

    if [[ -z "$name" || "$name" == *"|"* ]]
    then
        echo "Invalid passenger name"
        return
    fi

    echo "Enter age:"
    read -r age

    if [[ ! "$age" =~ ^[1-9][0-9]?[0-9]?$ ]]
    then
        echo "Invalid age"
        return
    fi

    if [ "$age" -gt 120 ]
    then
        echo "Invalid age"
        return
    fi

    # Gender array

    genders=("Male" "Female" "Other")

    echo "Select gender:"
    echo "1. Male"
    echo "2. Female"
    echo "3. Other"

    read -r gender_choice

    case $gender_choice in
        1) gender="${genders[0]}" ;;
        2) gender="${genders[1]}" ;;
        3) gender="${genders[2]}" ;;
        *)
            echo "Invalid gender choice"
            return
            ;;
    esac

    echo "Enter 10-digit mobile number:"
    read -r phone

    if [[ ! "$phone" =~ ^[0-9]{10}$ ]]
    then
        echo "Invalid mobile number"
        return
    fi

    # Find first available seat

    seat=0

    for ((i=1; i<=capacity; i++))
    do
        occupied=$(awk -F'|' -v id="$busid" \
        -v d="$journey" -v s="$i" '
        $2==id && $11==d &&
        $14==s && $19=="Confirmed" {
            count++
        }
        END {
            print count+0
        }' reservations.txt)

        if [ "$occupied" -eq 0 ]
        then
            seat=$i
            break
        fi
    done

    if [ "$seat" -eq 0 ]
    then
        echo "No seat available"
        return
    fi

    # Calculate GST and total fare

    tax=$(awk -v f="$fare" -v g="$gst" \
    'BEGIN {printf "%.2f",f*g/100}')

    total=$(awk -v f="$fare" -v t="$tax" \
    'BEGIN {printf "%.2f",f+t}')

    echo
    echo "========== PAYMENT DETAILS =========="
    echo "Passenger    : $name"
    echo "Bus ID       : $busid"
    echo "Route        : $source to $destination"
    echo "Journey Date : $journey"
    echo "Departure    : $time"
    echo "Seat Number  : $seat"
    echo "Base Fare    : Rs. $fare"
    echo "GST Rate     : $gst%"
    echo "GST Amount   : Rs. $tax"
    echo "Total Fare   : Rs. $total"
    echo "====================================="

    echo "Confirm reservation? (y/n)"
    read -r confirm

    if [ "$confirm" != "y" ] &&
       [ "$confirm" != "Y" ]
    then
        echo "Booking cancelled"
        return
    fi

    if bus_departed
    then
        echo "Booking closed because departure time has passed"
        return
    fi

    # Generate ticket ID

    count=$(awk 'END {print NR+0}' reservations.txt)

    ticket="T$((1001+count))"

    bookingdate=$(date +%F)
    bookingtime=$(date +%T)

    # Prepare reservation record

    reservation="$ticket|$busid|$name|$age|$gender|$phone|$source|$pickup|$destination|$drop|$journey|$time|$distance|$seat|$fare|$gst|$tax|$total|Confirmed|$bookingdate|$bookingtime"

    # Save reservation to file

    if printf '%s\n' "$reservation" >> reservations.txt
    then
        echo "Reservation saved successfully"
    else
        echo "Error: Unable to save reservation"
        return
    fi

    # Record payment transaction

    if printf '%s\n' "$ticket|$total|Payment|$bookingdate|$bookingtime" >> transactions.txt
    then
        echo "Payment recorded successfully"
    else
        echo "Warning: Payment record could not be saved"
        return
    fi

    echo
    echo "Ticket booked successfully!"

    print_ticket "$ticket"

}

# ==========================================
# PRINT TICKET
# ==========================================

print_ticket()
{
    awk -F'|' -v id="$1" '
    $1==id {
        print "=========================================="
        print "     KARNATAKA BUS RESERVATION SYSTEM"
        print "                 E-TICKET"
        print "=========================================="

        printf "%-18s : %s\n","Ticket ID",$1
        printf "%-18s : %s\n","Bus ID",$2
        printf "%-18s : %s\n","Passenger",$3
        printf "%-18s : %s\n","Age",$4
        printf "%-18s : %s\n","Gender",$5
        printf "%-18s : %s\n","Mobile",$6
        printf "%-18s : %s\n","Source",$7
        printf "%-18s : %s\n","Pickup Point",$8
        printf "%-18s : %s\n","Destination",$9
        printf "%-18s : %s\n","Drop Point",$10
        printf "%-18s : %s\n","Journey Date",$11
        printf "%-18s : %s\n","Departure",$12
        printf "%-18s : %s km\n","Distance",$13
        printf "%-18s : %s\n","Seat Number",$14

        print "------------------------------------------"

        printf "%-18s : Rs. %.2f\n","Base Fare",$15
        printf "%-18s : %s%%\n","GST Rate",$16
        printf "%-18s : Rs. %.2f\n","GST Amount",$17
        printf "%-18s : Rs. %.2f\n","Total Fare",$18

        print "------------------------------------------"

        printf "%-18s : %s\n","Status",$19
        printf "%-18s : %s\n","Booking Date",$20
        printf "%-18s : %s\n","Booking Time",$21

        print "=========================================="

        found=1
    }
    END {
        if(found!=1)
            print "Ticket not found"
    }' reservations.txt
}

# ==========================================
# VIEW TICKET
# ==========================================

view_ticket()
{
    echo "Enter Ticket ID:"
    read -r ticket

    print_ticket "$ticket"
}

# ==========================================
# SEARCH RESERVATIONS
# ==========================================

search_reservation()
{
    echo
    echo "========== SEARCH RESERVATIONS =========="
    echo "1. Search by passenger name"
    echo "2. Search by mobile number"
    echo "3. Search by journey date"
    echo "4. Search by destination"
    echo "5. Search by pickup point"
    echo "6. Search by bus ID"
    echo "7. Search by departure time"
    echo "8. Search by source city"
    echo "9. Search by gender"
    echo "10. Search by reservation status"

    echo "Enter choice:"
    read -r choice

    echo "Enter search value:"
    read -r value

    if [ -z "$value" ]
    then
        echo "Search value cannot be empty"
        return
    fi

    case $choice in

        1)
            awk -F'|' -v n="$value" \
            'index(tolower($3),tolower(n))' \
            reservations.txt | display_reservations
            ;;

        2)
            awk -F'|' -v p="$value" \
            '$6==p' reservations.txt |
            display_reservations
            ;;

        3)
            awk -F'|' -v d="$value" \
            '$11==d' reservations.txt |
            display_reservations
            ;;

        4)
            awk -F'|' -v d="$value" \
            'tolower($9)==tolower(d)' \
            reservations.txt | display_reservations
            ;;

        5)
            awk -F'|' -v p="$value" \
            'index(tolower($8),tolower(p))' \
            reservations.txt | display_reservations
            ;;

        6)
            awk -F'|' -v b="$value" \
            '$2==b' reservations.txt |
            display_reservations
            ;;

        7)
            awk -F'|' -v t="$value" \
            '$12==t' reservations.txt |
            display_reservations
            ;;

        8)
            awk -F'|' -v s="$value" \
            'tolower($7)==tolower(s)' \
            reservations.txt | display_reservations
            ;;

        9)
            awk -F'|' -v g="$value" \
            'tolower($5)==tolower(g)' \
            reservations.txt | display_reservations
            ;;

        10)
            awk -F'|' -v s="$value" \
            'tolower($19)==tolower(s)' \
            reservations.txt | display_reservations
            ;;

        *)
            echo "Invalid choice"
            ;;
    esac
}

# ==========================================
# CANCEL TICKET
# ==========================================

cancel_ticket()
{
    echo "Enter Ticket ID:"
    read -r ticket

    if [[ ! "$ticket" =~ ^T[0-9]+$ ]]
    then
        echo "Invalid Ticket ID"
        return
    fi

    record=$(grep "^$ticket|" reservations.txt)

    if [ -z "$record" ]
    then
        echo "Ticket not found"
        return
    fi

    status=$(echo "$record" | awk -F'|' '{print $19}')

    if [ "$status" != "Confirmed" ]
    then
        echo "Ticket is already cancelled"
        return
    fi

    journey=$(echo "$record" | awk -F'|' '{print $11}')
    time=$(echo "$record" | awk -F'|' '{print $12}')

    # Corrected departure time condition

    if bus_departed
    then
        echo "Cannot cancel after departure"
        return
    fi

    print_ticket "$ticket"

    echo "Confirm cancellation? (y/n)"
    read -r confirm

    if [ "$confirm" != "y" ] &&
       [ "$confirm" != "Y" ]
    then
        echo "Cancellation stopped"
        return
    fi

    if bus_departed
    then
        echo "Cannot cancel after departure"
        return
    fi

    # Update status permanently using SED

    sed -i.bak "/^$ticket|/s/|Confirmed|\([^|]*|[^|]*\)$/|Cancelled|\1/" reservations.txt

    if [ $? -ne 0 ]
    then
        echo "Cancellation failed"
        return
    fi

    refund=$(echo "$record" | awk -F'|' '{print $18}')

    echo "$ticket|$refund|Refund|$(date +%F)|$(date +%T)" >> transactions.txt

    if [ $? -ne 0 ]
    then
        echo "Warning: Ticket cancelled, but refund log failed"
        return
    fi

    echo
    echo "Ticket cancelled successfully"
    echo "Refund amount: Rs. $refund"
    echo "Reserved seat is now available"
}

# ==========================================
# DAILY JOURNEY REPORT
# ==========================================

daily_report()
{
    echo "Enter journey date (YYYY-MM-DD):"
    read -r journey

    awk -F'|' -v d="$journey" '
    $11==d {
        total++

        if($19=="Confirmed") {
            confirmed++
            revenue=revenue+$18
            gst=gst+$17

            if($5=="Male")
                male++
            else if($5=="Female")
                female++
            else
                other++

            if($4<18)
                minor++
            else if($4>=60)
                senior++
            else
                adult++
        }

        if($19=="Cancelled")
            cancelled++
    }
    END {
        print "========== DAILY JOURNEY REPORT =========="
        print "Journey Date          :",d
        print "Total Reservations    :",total+0
        print "Confirmed Tickets     :",confirmed+0
        print "Cancelled Tickets     :",cancelled+0
        print "Male Passengers       :",male+0
        print "Female Passengers     :",female+0
        print "Other Passengers      :",other+0
        print "Minors (Below 18)     :",minor+0
        print "Adults (18-59)        :",adult+0
        print "Senior Citizens (60+) :",senior+0

        printf "Total GST Amount      : Rs. %.2f\n",gst
        printf "Confirmed Ticket Value: Rs. %.2f\n",revenue

        print "=========================================="
    }' reservations.txt
}

# ==========================================
# PASSENGER COUNT BY ROUTE
# ==========================================

route_report()
{
    echo "Enter source city:"
    read -r source

    echo "Enter destination city:"
    read -r destination

    echo "Enter journey date:"
    read -r journey

    awk -F'|' -v s="$source" \
    -v d="$destination" -v j="$journey" '

    BEGIN {
        print "============== PASSENGER LIST =============="
        printf "%-8s %-20s %-10s %-6s\n",
        "PNR","NAME","GENDER","SEAT"
    }

    tolower($7)==tolower(s) &&
    tolower($9)==tolower(d) &&
    $11==j && $19=="Confirmed" {

        count++

        printf "%-8s %-20s %-10s %-6s\n",
        $1,$3,$5,$14

        if($5=="Male")
            male++
        else if($5=="Female")
            female++
        else
            other++
    }

    END {
        print "--------------------------------------------"
        print "Source          :",s
        print "Destination     :",d
        print "Journey Date    :",j
        print "Total Passengers:",count+0
        print "Male            :",male+0
        print "Female          :",female+0
        print "Other           :",other+0
        print "--------------------------------------------"
    }' reservations.txt
}

# ==========================================
# PASSENGERS BY PICKUP POINT
# ==========================================

pickup_report()
{
    echo "Enter pickup bus stand:"
    read -r pickup

    echo "Enter destination city:"
    read -r destination

    echo "Enter journey date:"
    read -r journey

    awk -F'|' -v p="$pickup" \
    -v d="$destination" -v j="$journey" '

    BEGIN {
        printf "%-8s %-20s %-10s %-6s\n",
        "PNR","NAME","GENDER","SEAT"
    }

    tolower($8)==tolower(p) &&
    tolower($9)==tolower(d) &&
    $11==j && $19=="Confirmed" {

        count++

        printf "%-8s %-20s %-10s %-6s\n",
        $1,$3,$5,$14
    }

    END {
        print "----------------------------------------"
        print "Pickup Point     :",p
        print "Destination      :",d
        print "Journey Date     :",j
        print "Total Passengers :",count+0
        print "----------------------------------------"
    }' reservations.txt
}

# ==========================================
# BOOKINGS MADE ON A SPECIFIC DATE
# ==========================================

booking_report()
{
    echo "Enter booking date (YYYY-MM-DD):"
    read -r bookingdate

    awk -F'|' -v d="$bookingdate" '
    $20==d {
        total++

        if($19=="Confirmed")
            active++

        if($19=="Cancelled")
            cancelled++
    }

    END {
        print "========== DAILY BOOKING REPORT =========="
        print "Booking Date        :",d
        print "Tickets Issued      :",total+0
        print "Currently Confirmed :",active+0
        print "Currently Cancelled :",cancelled+0
        print "=========================================="
    }' reservations.txt
}

# ==========================================
# PAYMENT AND REFUND REPORT
# ==========================================

payment_report()
{
    echo "Enter transaction date (YYYY-MM-DD):"
    read -r day

    awk -F'|' -v d="$day" '
    $4==d {

        if($3=="Payment") {
            payment=payment+$2
            payments++
        }

        if($3=="Refund") {
            refund=refund+$2
            refunds++
        }
    }

    END {
        print "========== PAYMENT REPORT =========="
        print "Transaction Date :",d
        print "Payments Made    :",payments+0
        print "Refunds Made     :",refunds+0

        printf "Total Payments   : Rs. %.2f\n",payment
        printf "Total Refunds    : Rs. %.2f\n",refund
        printf "Net Collection   : Rs. %.2f\n",payment-refund

        print "===================================="
    }' transactions.txt
}

# ==========================================
# FARE STATISTICS
# ==========================================

fare_statistics()
{
    awk -F'|' '

    BEGIN {
        max=0
        sum=0
    }

    {
        sum=sum+$8

        if($8>max)
            max=$8

        if(NR==1 || $8<min)
            min=$8
    }

    END {
        print "========== FARE STATISTICS =========="

        if(NR>0) {
            print "Total Buses  :",NR
            printf "Average Fare : Rs. %.2f\n",sum/NR
            printf "Highest Fare : Rs. %.2f\n",max
            printf "Lowest Fare  : Rs. %.2f\n",min
        }
        else
            print "No buses available"

        print "====================================="
    }' buses.txt
}

# ==========================================
# SORT BUSES BY FARE USING BUBBLE SORT
# ==========================================

sort_fare()
{
    fares=()
    ids=()

    while IFS='|' read -r id src pick dest drop tm km f tax cap type
    do
        ids+=("$id")
        fares+=("$f")
    done < buses.txt

    n=${#fares[@]}

    for ((i=0; i<n-1; i++))
    do
        for ((j=0; j<n-i-1; j++))
        do
            if [ "${fares[j]}" -gt "${fares[j+1]}" ]
            then
                temp=${fares[j]}
                fares[j]=${fares[j+1]}
                fares[j+1]=$temp

                temp=${ids[j]}
                ids[j]=${ids[j+1]}
                ids[j+1]=$temp
            fi
        done
    done

    echo
    echo "========== BUSES SORTED BY FARE =========="

    printf "%-10s %-14s %-14s %10s\n" \
    "BUS ID" "SOURCE" "DESTINATION" "FARE"

    for ((i=0; i<n; i++))
    do
        awk -F'|' -v id="${ids[i]}" '
        $1==id {
            printf "%-10s %-14s %-14s %10.2f\n",
            $1,$2,$4,$8
        }' buses.txt
    done
}

# ==========================================
# ADD NEW BUS
# ==========================================

add_bus()
{
    echo "Enter new bus ID (Example B111):"
    read -r id

    if [[ ! "$id" =~ ^B[0-9]+$ ]]
    then
        echo "Invalid bus ID"
        return
    fi

    if grep -q "^$id|" buses.txt
    then
        echo "Bus ID already exists"
        return
    fi

    echo "Enter source city:"
    read -r src

    echo "Enter pickup bus stand:"
    read -r pick

    echo "Enter destination city:"
    read -r dest

    echo "Enter drop bus stand:"
    read -r drop

    echo "Enter departure time (HH:MM):"
    read -r tm

    echo "Enter distance in km:"
    read -r km

    echo "Enter base fare (whole rupees):"
    read -r f

    echo "Enter GST rate:"
    read -r gst

    echo "Enter total seats:"
    read -r cap

    echo "Enter bus type:"
    read -r type

    if [[ ! "$km" =~ ^[1-9][0-9]*$ ||
          ! "$f" =~ ^[1-9][0-9]*$ ||
          ! "$cap" =~ ^[1-9][0-9]*$ ||
          ! "$gst" =~ ^(0|[1-9][0-9]?)$ ||
          ! "$tm" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]]
    then
        echo "Invalid numerical details"
        return
    fi

    for text in "$src" "$pick" "$dest" "$drop" "$type"
    do
        if [[ -z "$text" || "$text" == *"|"* ]]
        then
            echo "Invalid text field"
            return
        fi
    done

    echo "$id|$src|$pick|$dest|$drop|$tm|$km|$f|$gst|$cap|$type" >> buses.txt

    if [ $? -eq 0 ]
    then
        echo "New bus added successfully"
    else
        echo "Unable to save bus"
    fi
}

# ==========================================
# UPDATE BUS FARE
# ==========================================

update_fare()
{
    echo "Enter bus ID:"
    read -r busid

    if [[ ! "$busid" =~ ^B[0-9]+$ ]]
    then
        echo "Invalid bus ID"
        return
    fi

    record=$(grep "^$busid|" buses.txt)

    if [ -z "$record" ]
    then
        echo "Bus not found"
        return
    fi

    oldfare=$(echo "$record" | awk -F'|' '{print $8}')

    echo "Current fare: Rs. $oldfare"

    echo "Enter new fare:"
    read -r newfare

    if [[ ! "$newfare" =~ ^[1-9][0-9]*$ ]]
    then
        echo "Invalid fare"
        return
    fi

    awk -F'|' -v id="$busid" -v f="$newfare" '
    BEGIN {
        OFS="|"
    }

    $1==id {
        $8=f
    }

    {
        print $0
    }' buses.txt > buses.tmp

    if [ $? -eq 0 ]
    then
        if mv buses.tmp buses.txt
        then
            echo "Bus fare updated successfully"
        else
            echo "Fare update failed"
        fi
    else
        echo "Fare update failed"
    fi
}

# ==========================================
# DESTINATION-WISE PASSENGER COUNT
# ==========================================

destination_report()
{
    echo "Enter journey date:"
    read -r journey

    awk -F'|' -v d="$journey" '

    BEGIN {
        print "======= DESTINATION-WISE REPORT ======="
        printf "%-20s %10s\n","DESTINATION","PASSENGERS"
    }

    $11==d && $19=="Confirmed" {
        count[$9]++
        total++
    }

    END {
        for(city in count)
            printf "%-20s %10d\n",city,count[city]

        print "---------------------------------------"
        print "Total passengers:",total+0
    }' reservations.txt
}

# ==========================================
# EXPORT RESERVATION REPORT
# ==========================================

export_report()
{
    echo "Enter journey date:"
    read -r journey

    echo "BUS RESERVATION REPORT" > reports.txt

    echo "Generated by: $USER" >> reports.txt
    echo "Generated on: $(date)" >> reports.txt
    echo "Journey date: $journey" >> reports.txt
    echo "================================" >> reports.txt

    awk -F'|' -v d="$journey" \
    '$11==d' reservations.txt |
    display_reservations >> reports.txt

    echo "Report generated successfully"
    echo "Report saved in reports.txt"

    cat reports.txt
}

# ==========================================
# DISPLAY TRANSACTIONS
# ==========================================

display_transactions()
{
    awk -F'|' '

    BEGIN {
        printf "%-10s %12s %-12s %-12s %-10s\n",
        "TICKET","AMOUNT","TYPE","DATE","TIME"

        print "------------------------------------------------------------"
    }

    {
        printf "%-10s %12.2f %-12s %-12s %-10s\n",
        $1,$2,$3,$4,$5
    }

    END {
        print "------------------------------------------------------------"
        print "Total transactions:",NR
    }' transactions.txt
}

# ==========================================
# ADMINISTRATOR MENU
# ==========================================

admin_menu()
{
    correct_pin="1234"

    echo "Enter administrator PIN:"
    read -rs pin
    echo

    if [ "$pin" != "$correct_pin" ]
    then
        echo "Incorrect PIN"
        return
    fi

    echo "Login successful"

    while true
    do
        echo
        echo "========== ADMINISTRATOR MENU =========="
        echo "1. Display all reservations"
        echo "2. Search reservations"
        echo "3. Daily journey report"
        echo "4. Passenger count by route"
        echo "5. Daily booking report"
        echo "6. Payment and refund report"
        echo "7. Fare statistics"
        echo "8. Sort buses by fare"
        echo "9. Add new bus"
        echo "10. Update bus fare"
        echo "11. Export report"
        echo "12. View transactions"
        echo "13. Return to main menu"
        echo "14. Passenger count by pickup point"
        echo "15. Destination-wise passenger report"
        echo "========================================"

        echo "Enter your choice:"
        read -r choice || return

        case $choice in

            1)
                display_reservations < reservations.txt
                ;;

            2)
                search_reservation
                ;;

            3)
                daily_report
                ;;

            4)
                route_report
                ;;

            5)
                booking_report
                ;;

            6)
                payment_report
                ;;

            7)
                fare_statistics
                ;;

            8)
                sort_fare
                ;;

            9)
                add_bus
                ;;

            10)
                update_fare
                ;;

            11)
                export_report
                ;;

            12)
                display_transactions
                ;;

            13)
                break
                ;;

            14)
                pickup_report
                ;;

            15)
                destination_report
                ;;

            *)
                echo "Invalid choice"
                ;;
        esac
    done
}

# ==========================================
# MAIN MENU
# ==========================================

while true
do
    echo
    echo "=========================================="
    echo "   BUS TICKET RESERVATION AND MANAGEMENT"
    echo "                KARNATAKA"
    echo "=========================================="
    echo "1. Display available buses"
    echo "2. Search bus"
    echo "3. Check seat availability"
    echo "4. Book ticket"
    echo "5. View booked ticket"
    echo "6. Cancel ticket"
    echo "7. Administrator login"
    echo "8. Exit"
    echo "=========================================="

    echo "Enter your choice:"
    read -r choice || exit 0

    case $choice in

        1)
            display_buses
            ;;

        2)
            search_bus
            ;;

        3)
            check_availability
            ;;

        4)
            book_ticket
            ;;

        5)
            view_ticket
            ;;

        6)
            cancel_ticket
            ;;

        7)
            admin_menu
            ;;

        8)
            echo "Thank you for using our reservation system"
            exit 0
            ;;

        *)
            echo "Invalid choice"
            ;;
    esac
done

#!/bin/bash

# BUS TICKET RESERVATION AND MANAGEMENT SYSTEM
# Compatible with Ubuntu, Linux and macOS

export TZ="Asia/Kolkata"
umask 077

touch buses.txt reservations.txt transactions.txt reports.txt

# Correct missing capacity in the original B102 sample record
if grep -q '^B102|Mysuru|Suburban Bus Stand|Bengaluru|Majestic|09:30|145|600|5|AC$' buses.txt
then
    sed -i.bak '/^B102|/s/|600|5|AC$/|600|5|40|AC/' buses.txt
fi

# ==========================================
# DISPLAY BUS TABLE
# ==========================================

bus_table()
{
    awk -F'|' '
    BEGIN {
        printf "%-7s %-12s %-14s %-8s %6s %9s %6s %-12s\n",
        "ID","SOURCE","DESTINATION","TIME","KM","FARE","SEATS","TYPE"
        print "--------------------------------------------------------------------------------"
    }
    {
        printf "%-7s %-12s %-14s %-8s %6d %9.2f %6d %-12s\n",
        $1,$2,$4,$6,$7,$8,$10,$11
    }
    END {
        print "--------------------------------------------------------------------------------"
        print "Total buses:",NR

        if(NR==0)
            print "No buses found"
    }'
}

display_buses()
{
    echo
    echo "================ AVAILABLE BUSES ================"
    bus_table < buses.txt
}

# ==========================================
# DISPLAY RESERVATION TABLE
# ==========================================

display_reservations()
{
    awk -F'|' '
    BEGIN {
        printf "%-7s %-6s %-20s %-4s %-8s %-12s %-14s %-12s %-5s %9s %-10s\n", "PNR", "BUS", "NAME", "AGE", "GENDER", "SOURCE", "DESTINATION", "DATE", "SEAT", "TOTAL", "STATUS"
        print "-------------------------------------------------------------------------------------------------------------------"
    }

    {
        printf "%-7s %-6s %-20s %-4s %-8s %-12s %-14s %-12s %-5s %9.2f %-10s\n", $1, $2, $3, $4, $5, $7, $9, $11, $14, $18, $19
    }

    END {
        print "-------------------------------------------------------------------------------------------------------------------"
        print "Total records:", NR

        if (NR == 0) {
            print "No reservations found"
        }
    }'
}

# ==========================================
# SEARCH BUS
# ==========================================

search_bus()
{
    echo
    echo "========== SEARCH BUS =========="
    echo "1. Search by source"
    echo "2. Search by destination"
    echo "3. Search by pickup bus stand"
    echo "4. Search by departure time"
    echo "5. Search by source and destination"
    echo "6. Search by maximum fare"
    echo "7. Search by drop-off bus stand"

    echo "Enter your choice:"
    read -r choice

    case $choice in

        1)
            echo "Enter source city:"
            read -r source

            awk -F'|' -v s="$source" \
            'tolower($2)==tolower(s)' buses.txt |
            bus_table
            ;;

        2)
            echo "Enter destination:"
            read -r destination

            awk -F'|' -v d="$destination" \
            'tolower($4)==tolower(d)' buses.txt |
            bus_table
            ;;

        3)
            echo "Enter pickup bus stand:"
            read -r stand

            awk -F'|' -v p="$stand" \
            'index(tolower($3),tolower(p))' buses.txt |
            bus_table
            ;;

        4)
            echo "Enter departure time (HH:MM):"
            read -r time

            awk -F'|' -v t="$time" \
            '$6==t' buses.txt |
            bus_table
            ;;

        5)
            echo "Enter source city:"
            read -r source

            echo "Enter destination city:"
            read -r destination

            awk -F'|' -v s="$source" -v d="$destination" \
            'tolower($2)==tolower(s) &&
             tolower($4)==tolower(d)' buses.txt |
            bus_table
            ;;

        6)
            echo "Enter maximum fare:"
            read -r amount

            if [[ "$amount" =~ ^[0-9]+$ ]]
            then
                awk -F'|' -v a="$amount" \
                '$8<=a' buses.txt |
                bus_table
            else
                echo "Invalid amount"
            fi
            ;;

        7)
            echo "Enter drop-off bus stand:"
            read -r stand

            awk -F'|' -v p="$stand" \
            'index(tolower($5),tolower(p))' buses.txt |
            bus_table
            ;;

        *)
            echo "Invalid choice"
            ;;
    esac
}

# ==========================================
# VALIDATE JOURNEY DATE
# ==========================================

valid_date()
{
    if [[ ! "$1" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]
    then
        return 1
    fi

    # Linux date validation
    checked=$(date -d "$1" +%F 2>/dev/null)

    # macOS date validation
    if [ -z "$checked" ]
    then
        checked=$(date -j -f "%Y-%m-%d" "$1" +%F 2>/dev/null)
    fi

    if [ "$checked" != "$1" ]
    then
        return 1
    fi

    today=$(date +%F)

    if [[ "$1" < "$today" ]]
    then
        return 1
    fi

    return 0
}

# ==========================================
# CHECK WHETHER BUS HAS ALREADY DEPARTED
# ==========================================

bus_departed()
{
    today=$(date +%F)
    currenttime=$(date +%H:%M)

    if [[ "$journey" < "$today" ]]
    then
        return 0
    fi

    if [ "$journey" = "$today" ]
    then
        if [[ "$time" < "$currenttime" ||
              "$time" == "$currenttime" ]]
        then
            return 0
        fi
    fi

    return 1
}

# ==========================================
# CALCULATE AVAILABLE SEATS
# ==========================================

calculate_seats()
{
    capacity=$(awk -F'|' -v id="$busid" \
    '$1==id {print $10}' buses.txt)

    booked=$(awk -F'|' -v id="$busid" -v d="$journey" '
    $2==id && $11==d && $19=="Confirmed" {
        count++
    }
    END {
        print count+0
    }' reservations.txt)

    available=$((capacity-booked))
}

# ==========================================
# CHECK SEAT AVAILABILITY
# ==========================================

check_availability()
{
    display_buses

    echo "Enter bus ID:"
    read -r busid

    if [[ ! "$busid" =~ ^B[0-9]+$ ]]
    then
        echo "Invalid bus ID"
        return
    fi

    if ! grep -q "^$busid|" buses.txt
    then
        echo "Bus not found"
        return
    fi

    echo "Enter journey date (YYYY-MM-DD):"
    read -r journey

    if ! valid_date "$journey"
    then
        echo "Invalid or past journey date"
        return
    fi

    calculate_seats

    time=$(awk -F'|' -v id="$busid" \
    '$1==id {print $6}' buses.txt)

    echo
    echo "========== SEAT AVAILABILITY =========="
    echo "Bus ID          : $busid"
    echo "Journey Date    : $journey"
    echo "Departure Time  : $time"
    echo "Total Seats     : $capacity"
    echo "Reserved Seats  : $booked"
    echo "Available Seats : $available"
    echo "======================================="

    if bus_departed
    then
        echo "Bus departure time has passed"
        echo "Booking is closed"
        return
    fi

    if [ "$available" -le 0 ]
    then
        echo "BUS IS FULLY BOOKED"
    else
        echo "Booking is open"
    fi

    echo
    echo "Seat status:"

    for ((i=1; i<=capacity; i++))
    do
        occupied=$(awk -F'|' -v id="$busid" \
        -v d="$journey" -v s="$i" '
        $2==id && $11==d &&
        $14==s && $19=="Confirmed" {
            count++
        }
        END {
            print count+0
        }' reservations.txt)

        if [ "$occupied" -eq 0 ]
        then
            printf "[%02d:FREE] " "$i"
        else
            printf "[%02d:BOOK] " "$i"
        fi

        if ((i%5==0))
        then
            echo
        fi
    done

    echo
}

# ==========================================
# BOOK TICKET
# ==========================================

book_ticket()
{
    display_buses

    echo "Enter bus ID:"
    read -r busid

    if [[ ! "$busid" =~ ^B[0-9]+$ ]]
    then
        echo "Invalid bus ID"
        return
    fi

    bus=$(grep "^$busid|" buses.txt)

    if [ -z "$bus" ]
    then
        echo "Bus not found"
        return
    fi

    echo "Enter journey date (YYYY-MM-DD):"
    read -r journey

    if ! valid_date "$journey"
    then
        echo "Invalid or past journey date"
        return
    fi

    # Extract bus details

    source=$(echo "$bus" | awk -F'|' '{print $2}')
    pickup=$(echo "$bus" | awk -F'|' '{print $3}')
    destination=$(echo "$bus" | awk -F'|' '{print $4}')
    drop=$(echo "$bus" | awk -F'|' '{print $5}')
    time=$(echo "$bus" | awk -F'|' '{print $6}')
    distance=$(echo "$bus" | awk -F'|' '{print $7}')
    fare=$(echo "$bus" | awk -F'|' '{print $8}')
    gst=$(echo "$bus" | awk -F'|' '{print $9}')

    # Check departure time

    if bus_departed
    then
        echo "Bus departure time has passed"
        return
    fi

    # Check seat availability

    calculate_seats

    if [ "$available" -le 0 ]
    then
        echo "Sorry! Bus is fully booked"
        return
    fi

    echo "Available seats: $available"

    # Passenger details

    echo "Enter passenger name:"
    read -r name

    if [[ -z "$name" || "$name" == *"|"* ]]
    then
        echo "Invalid passenger name"
        return
    fi

    echo "Enter age:"
    read -r age

    if [[ ! "$age" =~ ^[1-9][0-9]?[0-9]?$ ]]
    then
        echo "Invalid age"
        return
    fi

    if [ "$age" -gt 120 ]
    then
        echo "Invalid age"
        return
    fi

    # Gender array

    genders=("Male" "Female" "Other")

    echo "Select gender:"
    echo "1. Male"
    echo "2. Female"
    echo "3. Other"

    read -r gender_choice

    case $gender_choice in
        1) gender="${genders[0]}" ;;
        2) gender="${genders[1]}" ;;
        3) gender="${genders[2]}" ;;
        *)
            echo "Invalid gender choice"
            return
            ;;
    esac

    echo "Enter 10-digit mobile number:"
    read -r phone

    if [[ ! "$phone" =~ ^[0-9]{10}$ ]]
    then
        echo "Invalid mobile number"
        return
    fi

    # Find first available seat

    seat=0

    for ((i=1; i<=capacity; i++))
    do
        occupied=$(awk -F'|' -v id="$busid" \
        -v d="$journey" -v s="$i" '
        $2==id && $11==d &&
        $14==s && $19=="Confirmed" {
            count++
        }
        END {
            print count+0
        }' reservations.txt)

        if [ "$occupied" -eq 0 ]
        then
            seat=$i
            break
        fi
    done

    if [ "$seat" -eq 0 ]
    then
        echo "No seat available"
        return
    fi

    # Calculate GST and total fare

    tax=$(awk -v f="$fare" -v g="$gst" \
    'BEGIN {printf "%.2f",f*g/100}')

    total=$(awk -v f="$fare" -v t="$tax" \
    'BEGIN {printf "%.2f",f+t}')

    echo
    echo "========== PAYMENT DETAILS =========="
    echo "Passenger    : $name"
    echo "Bus ID       : $busid"
    echo "Route        : $source to $destination"
    echo "Journey Date : $journey"
    echo "Departure    : $time"
    echo "Seat Number  : $seat"
    echo "Base Fare    : Rs. $fare"
    echo "GST Rate     : $gst%"
    echo "GST Amount   : Rs. $tax"
    echo "Total Fare   : Rs. $total"
    echo "====================================="

    echo "Confirm reservation? (y/n)"
    read -r confirm

    if [ "$confirm" != "y" ] &&
       [ "$confirm" != "Y" ]
    then
        echo "Booking cancelled"
        return
    fi

    if bus_departed
    then
        echo "Booking closed because departure time has passed"
        return
    fi

    # Generate ticket ID

    count=$(awk 'END {print NR+0}' reservations.txt)

    ticket="T$((1001+count))"

    bookingdate=$(date +%F)
    bookingtime=$(date +%T)

    # Store reservation details

    echo 
"$ticket|$busid|$name|$age|$gender|$phone|$source|$pickup|$destination|$drop|$journey|$time|$distance|$seat|$fare|$gst|$tax|$total|Confirmed|$bookingdate|$bookingtime" 
>> reservations.txt

    if [ $? -ne 0 ]
    then
        echo "Unable to save reservation"
        return
    fi

    # Record simulated payment

    echo "$ticket|$total|Payment|$bookingdate|$bookingtime" >> transactions.txt

    if [ $? -ne 0 ]
    then
        echo "Warning: Reservation saved, but payment log failed"
    fi

    echo
    echo "Ticket booked successfully!"

    print_ticket "$ticket"
}

# ==========================================
# PRINT TICKET
# ==========================================

print_ticket()
{
    awk -F'|' -v id="$1" '
    $1==id {
        print "=========================================="
        print "     KARNATAKA BUS RESERVATION SYSTEM"
        print "                 E-TICKET"
        print "=========================================="

        printf "%-18s : %s\n","Ticket ID",$1
        printf "%-18s : %s\n","Bus ID",$2
        printf "%-18s : %s\n","Passenger",$3
        printf "%-18s : %s\n","Age",$4
        printf "%-18s : %s\n","Gender",$5
        printf "%-18s : %s\n","Mobile",$6
        printf "%-18s : %s\n","Source",$7
        printf "%-18s : %s\n","Pickup Point",$8
        printf "%-18s : %s\n","Destination",$9
        printf "%-18s : %s\n","Drop Point",$10
        printf "%-18s : %s\n","Journey Date",$11
        printf "%-18s : %s\n","Departure",$12
        printf "%-18s : %s km\n","Distance",$13
        printf "%-18s : %s\n","Seat Number",$14

        print "------------------------------------------"

        printf "%-18s : Rs. %.2f\n","Base Fare",$15
        printf "%-18s : %s%%\n","GST Rate",$16
        printf "%-18s : Rs. %.2f\n","GST Amount",$17
        printf "%-18s : Rs. %.2f\n","Total Fare",$18

        print "------------------------------------------"

        printf "%-18s : %s\n","Status",$19
        printf "%-18s : %s\n","Booking Date",$20
        printf "%-18s : %s\n","Booking Time",$21

        print "=========================================="

        found=1
    }
    END {
        if(found!=1)
            print "Ticket not found"
    }' reservations.txt
}

# ==========================================
# VIEW TICKET
# ==========================================

view_ticket()
{
    echo "Enter Ticket ID:"
    read -r ticket

    print_ticket "$ticket"
}

# ==========================================
# SEARCH RESERVATIONS
# ==========================================

search_reservation()
{
    echo
    echo "========== SEARCH RESERVATIONS =========="
    echo "1. Search by passenger name"
    echo "2. Search by mobile number"
    echo "3. Search by journey date"
    echo "4. Search by destination"
    echo "5. Search by pickup point"
    echo "6. Search by bus ID"
    echo "7. Search by departure time"
    echo "8. Search by source city"
    echo "9. Search by gender"
    echo "10. Search by reservation status"

    echo "Enter choice:"
    read -r choice

    echo "Enter search value:"
    read -r value

    if [ -z "$value" ]
    then
        echo "Search value cannot be empty"
        return
    fi

    case $choice in

        1)
            awk -F'|' -v n="$value" \
            'index(tolower($3),tolower(n))' \
            reservations.txt | display_reservations
            ;;

        2)
            awk -F'|' -v p="$value" \
            '$6==p' reservations.txt |
            display_reservations
            ;;

        3)
            awk -F'|' -v d="$value" \
            '$11==d' reservations.txt |
            display_reservations
            ;;

        4)
            awk -F'|' -v d="$value" \
            'tolower($9)==tolower(d)' \
            reservations.txt | display_reservations
            ;;

        5)
            awk -F'|' -v p="$value" \
            'index(tolower($8),tolower(p))' \
            reservations.txt | display_reservations
            ;;

        6)
            awk -F'|' -v b="$value" \
            '$2==b' reservations.txt |
            display_reservations
            ;;

        7)
            awk -F'|' -v t="$value" \
            '$12==t' reservations.txt |
            display_reservations
            ;;

        8)
            awk -F'|' -v s="$value" \
            'tolower($7)==tolower(s)' \
            reservations.txt | display_reservations
            ;;

        9)
            awk -F'|' -v g="$value" \
            'tolower($5)==tolower(g)' \
            reservations.txt | display_reservations
            ;;

        10)
            awk -F'|' -v s="$value" \
            'tolower($19)==tolower(s)' \
            reservations.txt | display_reservations
            ;;

        *)
            echo "Invalid choice"
            ;;
    esac
}

# ==========================================
# CANCEL TICKET
# ==========================================

cancel_ticket()
{
    echo "Enter Ticket ID:"
    read -r ticket

    if [[ ! "$ticket" =~ ^T[0-9]+$ ]]
    then
        echo "Invalid Ticket ID"
        return
    fi

    record=$(grep "^$ticket|" reservations.txt)

    if [ -z "$record" ]
    then
        echo "Ticket not found"
        return
    fi

    status=$(echo "$record" | awk -F'|' '{print $19}')

    if [ "$status" != "Confirmed" ]
    then
        echo "Ticket is already cancelled"
        return
    fi

    journey=$(echo "$record" | awk -F'|' '{print $11}')
    time=$(echo "$record" | awk -F'|' '{print $12}')

    # Corrected departure time condition

    if bus_departed
    then
        echo "Cannot cancel after departure"
        return
    fi

    print_ticket "$ticket"

    echo "Confirm cancellation? (y/n)"
    read -r confirm

    if [ "$confirm" != "y" ] &&
       [ "$confirm" != "Y" ]
    then
        echo "Cancellation stopped"
        return
    fi

    if bus_departed
    then
        echo "Cannot cancel after departure"
        return
    fi

    # Update status permanently using SED

    sed -i.bak "/^$ticket|/s/|Confirmed|\([^|]*|[^|]*\)$/|Cancelled|\1/" reservations.txt

    if [ $? -ne 0 ]
    then
        echo "Cancellation failed"
        return
    fi

    refund=$(echo "$record" | awk -F'|' '{print $18}')

    echo "$ticket|$refund|Refund|$(date +%F)|$(date +%T)" >> transactions.txt

    if [ $? -ne 0 ]
    then
        echo "Warning: Ticket cancelled, but refund log failed"
        return
    fi

    echo
    echo "Ticket cancelled successfully"
    echo "Refund amount: Rs. $refund"
    echo "Reserved seat is now available"
}

# ==========================================
# DAILY JOURNEY REPORT
# ==========================================

daily_report()
{
    echo "Enter journey date (YYYY-MM-DD):"
    read -r journey

    awk -F'|' -v d="$journey" '
    $11==d {
        total++

        if($19=="Confirmed") {
            confirmed++
            revenue=revenue+$18
            gst=gst+$17

            if($5=="Male")
                male++
            else if($5=="Female")
                female++
            else
                other++

            if($4<18)
                minor++
            else if($4>=60)
                senior++
            else
                adult++
        }

        if($19=="Cancelled")
            cancelled++
    }
    END {
        print "========== DAILY JOURNEY REPORT =========="
        print "Journey Date          :",d
        print "Total Reservations    :",total+0
        print "Confirmed Tickets     :",confirmed+0
        print "Cancelled Tickets     :",cancelled+0
        print "Male Passengers       :",male+0
        print "Female Passengers     :",female+0
        print "Other Passengers      :",other+0
        print "Minors (Below 18)     :",minor+0
        print "Adults (18-59)        :",adult+0
        print "Senior Citizens (60+) :",senior+0

        printf "Total GST Amount      : Rs. %.2f\n",gst
        printf "Confirmed Ticket Value: Rs. %.2f\n",revenue

        print "=========================================="
    }' reservations.txt
}

# ==========================================
# PASSENGER COUNT BY ROUTE
# ==========================================

route_report()
{
    echo "Enter source city:"
    read -r source

    echo "Enter destination city:"
    read -r destination

    echo "Enter journey date:"
    read -r journey

    awk -F'|' -v s="$source" \
    -v d="$destination" -v j="$journey" '

    BEGIN {
        print "============== PASSENGER LIST =============="
        printf "%-8s %-20s %-10s %-6s\n",
        "PNR","NAME","GENDER","SEAT"
    }

    tolower($7)==tolower(s) &&
    tolower($9)==tolower(d) &&
    $11==j && $19=="Confirmed" {

        count++

        printf "%-8s %-20s %-10s %-6s\n",
        $1,$3,$5,$14

        if($5=="Male")
            male++
        else if($5=="Female")
            female++
        else
            other++
    }

    END {
        print "--------------------------------------------"
        print "Source          :",s
        print "Destination     :",d
        print "Journey Date    :",j
        print "Total Passengers:",count+0
        print "Male            :",male+0
        print "Female          :",female+0
        print "Other           :",other+0
        print "--------------------------------------------"
    }' reservations.txt
}

# ==========================================
# PASSENGERS BY PICKUP POINT
# ==========================================

pickup_report()
{
    echo "Enter pickup bus stand:"
    read -r pickup

    echo "Enter destination city:"
    read -r destination

    echo "Enter journey date:"
    read -r journey

    awk -F'|' -v p="$pickup" \
    -v d="$destination" -v j="$journey" '

    BEGIN {
        printf "%-8s %-20s %-10s %-6s\n",
        "PNR","NAME","GENDER","SEAT"
    }

    tolower($8)==tolower(p) &&
    tolower($9)==tolower(d) &&
    $11==j && $19=="Confirmed" {

        count++

        printf "%-8s %-20s %-10s %-6s\n",
        $1,$3,$5,$14
    }

    END {
        print "----------------------------------------"
        print "Pickup Point     :",p
        print "Destination      :",d
        print "Journey Date     :",j
        print "Total Passengers :",count+0
        print "----------------------------------------"
    }' reservations.txt
}

# ==========================================
# BOOKINGS MADE ON A SPECIFIC DATE
# ==========================================

booking_report()
{
    echo "Enter booking date (YYYY-MM-DD):"
    read -r bookingdate

    awk -F'|' -v d="$bookingdate" '
    $20==d {
        total++

        if($19=="Confirmed")
            active++

        if($19=="Cancelled")
            cancelled++
    }

    END {
        print "========== DAILY BOOKING REPORT =========="
        print "Booking Date        :",d
        print "Tickets Issued      :",total+0
        print "Currently Confirmed :",active+0
        print "Currently Cancelled :",cancelled+0
        print "=========================================="
    }' reservations.txt
}

# ==========================================
# PAYMENT AND REFUND REPORT
# ==========================================

payment_report()
{
    echo "Enter transaction date (YYYY-MM-DD):"
    read -r day

    awk -F'|' -v d="$day" '
    $4==d {

        if($3=="Payment") {
            payment=payment+$2
            payments++
        }

        if($3=="Refund") {
            refund=refund+$2
            refunds++
        }
    }

    END {
        print "========== PAYMENT REPORT =========="
        print "Transaction Date :",d
        print "Payments Made    :",payments+0
        print "Refunds Made     :",refunds+0

        printf "Total Payments   : Rs. %.2f\n",payment
        printf "Total Refunds    : Rs. %.2f\n",refund
        printf "Net Collection   : Rs. %.2f\n",payment-refund

        print "===================================="
    }' transactions.txt
}

# ==========================================
# FARE STATISTICS
# ==========================================

fare_statistics()
{
    awk -F'|' '

    BEGIN {
        max=0
        sum=0
    }

    {
        sum=sum+$8

        if($8>max)
            max=$8

        if(NR==1 || $8<min)
            min=$8
    }

    END {
        print "========== FARE STATISTICS =========="

        if(NR>0) {
            print "Total Buses  :",NR
            printf "Average Fare : Rs. %.2f\n",sum/NR
            printf "Highest Fare : Rs. %.2f\n",max
            printf "Lowest Fare  : Rs. %.2f\n",min
        }
        else
            print "No buses available"

        print "====================================="
    }' buses.txt
}

# ==========================================
# SORT BUSES BY FARE USING BUBBLE SORT
# ==========================================

sort_fare()
{
    fares=()
    ids=()

    while IFS='|' read -r id src pick dest drop tm km f tax cap type
    do
        ids+=("$id")
        fares+=("$f")
    done < buses.txt

    n=${#fares[@]}

    for ((i=0; i<n-1; i++))
    do
        for ((j=0; j<n-i-1; j++))
        do
            if [ "${fares[j]}" -gt "${fares[j+1]}" ]
            then
                temp=${fares[j]}
                fares[j]=${fares[j+1]}
                fares[j+1]=$temp

                temp=${ids[j]}
                ids[j]=${ids[j+1]}
                ids[j+1]=$temp
            fi
        done
    done

    echo
    echo "========== BUSES SORTED BY FARE =========="

    printf "%-10s %-14s %-14s %10s\n" \
    "BUS ID" "SOURCE" "DESTINATION" "FARE"

    for ((i=0; i<n; i++))
    do
        awk -F'|' -v id="${ids[i]}" '
        $1==id {
            printf "%-10s %-14s %-14s %10.2f\n",
            $1,$2,$4,$8
        }' buses.txt
    done
}

# ==========================================
# ADD NEW BUS
# ==========================================

add_bus()
{
    echo "Enter new bus ID (Example B111):"
    read -r id

    if [[ ! "$id" =~ ^B[0-9]+$ ]]
    then
        echo "Invalid bus ID"
        return
    fi

    if grep -q "^$id|" buses.txt
    then
        echo "Bus ID already exists"
        return
    fi

    echo "Enter source city:"
    read -r src

    echo "Enter pickup bus stand:"
    read -r pick

    echo "Enter destination city:"
    read -r dest

    echo "Enter drop bus stand:"
    read -r drop

    echo "Enter departure time (HH:MM):"
    read -r tm

    echo "Enter distance in km:"
    read -r km

    echo "Enter base fare (whole rupees):"
    read -r f

    echo "Enter GST rate:"
    read -r gst

    echo "Enter total seats:"
    read -r cap

    echo "Enter bus type:"
    read -r type

    if [[ ! "$km" =~ ^[1-9][0-9]*$ ||
          ! "$f" =~ ^[1-9][0-9]*$ ||
          ! "$cap" =~ ^[1-9][0-9]*$ ||
          ! "$gst" =~ ^(0|[1-9][0-9]?)$ ||
          ! "$tm" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]]
    then
        echo "Invalid numerical details"
        return
    fi

    for text in "$src" "$pick" "$dest" "$drop" "$type"
    do
        if [[ -z "$text" || "$text" == *"|"* ]]
        then
            echo "Invalid text field"
            return
        fi
    done

    echo "$id|$src|$pick|$dest|$drop|$tm|$km|$f|$gst|$cap|$type" >> buses.txt

    if [ $? -eq 0 ]
    then
        echo "New bus added successfully"
    else
        echo "Unable to save bus"
    fi
}

# ==========================================
# UPDATE BUS FARE
# ==========================================

update_fare()
{
    echo "Enter bus ID:"
    read -r busid

    if [[ ! "$busid" =~ ^B[0-9]+$ ]]
    then
        echo "Invalid bus ID"
        return
    fi

    record=$(grep "^$busid|" buses.txt)

    if [ -z "$record" ]
    then
        echo "Bus not found"
        return
    fi

    oldfare=$(echo "$record" | awk -F'|' '{print $8}')

    echo "Current fare: Rs. $oldfare"

    echo "Enter new fare:"
    read -r newfare

    if [[ ! "$newfare" =~ ^[1-9][0-9]*$ ]]
    then
        echo "Invalid fare"
        return
    fi

    awk -F'|' -v id="$busid" -v f="$newfare" '
    BEGIN {
        OFS="|"
    }

    $1==id {
        $8=f
    }

    {
        print $0
    }' buses.txt > buses.tmp

    if [ $? -eq 0 ]
    then
        if mv buses.tmp buses.txt
        then
            echo "Bus fare updated successfully"
        else
            echo "Fare update failed"
        fi
    else
        echo "Fare update failed"
    fi
}

# ==========================================
# DESTINATION-WISE PASSENGER COUNT
# ==========================================

destination_report()
{
    echo "Enter journey date:"
    read -r journey

    awk -F'|' -v d="$journey" '

    BEGIN {
        print "======= DESTINATION-WISE REPORT ======="
        printf "%-20s %10s\n","DESTINATION","PASSENGERS"
    }

    $11==d && $19=="Confirmed" {
        count[$9]++
        total++
    }

    END {
        for(city in count)
            printf "%-20s %10d\n",city,count[city]

        print "---------------------------------------"
        print "Total passengers:",total+0
    }' reservations.txt
}

# ==========================================
# EXPORT RESERVATION REPORT
# ==========================================

export_report()
{
    echo "Enter journey date:"
    read -r journey

    echo "BUS RESERVATION REPORT" > reports.txt

    echo "Generated by: $USER" >> reports.txt
    echo "Generated on: $(date)" >> reports.txt
    echo "Journey date: $journey" >> reports.txt
    echo "================================" >> reports.txt

    awk -F'|' -v d="$journey" \
    '$11==d' reservations.txt |
    display_reservations >> reports.txt

    echo "Report generated successfully"
    echo "Report saved in reports.txt"

    cat reports.txt
}

# ==========================================
# DISPLAY TRANSACTIONS
# ==========================================

display_transactions()
{
    awk -F'|' '

    BEGIN {
        printf "%-10s %12s %-12s %-12s %-10s\n",
        "TICKET","AMOUNT","TYPE","DATE","TIME"

        print "------------------------------------------------------------"
    }

    {
        printf "%-10s %12.2f %-12s %-12s %-10s\n",
        $1,$2,$3,$4,$5
    }

    END {
        print "------------------------------------------------------------"
        print "Total transactions:",NR
    }' transactions.txt
}

# ==========================================
# ADMINISTRATOR MENU
# ==========================================

admin_menu()
{
    correct_pin="1234"

    echo "Enter administrator PIN:"
    read -rs pin
    echo

    if [ "$pin" != "$correct_pin" ]
    then
        echo "Incorrect PIN"
        return
    fi

    echo "Login successful"

    while true
    do
        echo
        echo "========== ADMINISTRATOR MENU =========="
        echo "1. Display all reservations"
        echo "2. Search reservations"
        echo "3. Daily journey report"
        echo "4. Passenger count by route"
        echo "5. Daily booking report"
        echo "6. Payment and refund report"
        echo "7. Fare statistics"
        echo "8. Sort buses by fare"
        echo "9. Add new bus"
        echo "10. Update bus fare"
        echo "11. Export report"
        echo "12. View transactions"
        echo "13. Return to main menu"
        echo "14. Passenger count by pickup point"
        echo "15. Destination-wise passenger report"
        echo "========================================"

        echo "Enter your choice:"
        read -r choice || return

        case $choice in

            1)
                display_reservations < reservations.txt
                ;;

            2)
                search_reservation
                ;;

            3)
                daily_report
                ;;

            4)
                route_report
                ;;

            5)
                booking_report
                ;;

            6)
                payment_report
                ;;

            7)
                fare_statistics
                ;;

            8)
                sort_fare
                ;;

            9)
                add_bus
                ;;

            10)
                update_fare
                ;;

            11)
                export_report
                ;;

            12)
                display_transactions
                ;;

            13)
                break
                ;;

            14)
                pickup_report
                ;;

            15)
                destination_report
                ;;

            *)
                echo "Invalid choice"
                ;;
        esac
    done
}

# ==========================================
# MAIN MENU
# ==========================================

while true
do
    echo
    echo "=========================================="
    echo "   BUS TICKET RESERVATION AND MANAGEMENT"
    echo "                KARNATAKA"
    echo "=========================================="
    echo "1. Display available buses"
    echo "2. Search bus"
    echo "3. Check seat availability"
    echo "4. Book ticket"
    echo "5. View booked ticket"
    echo "6. Cancel ticket"
    echo "7. Administrator login"
    echo "8. Exit"
    echo "=========================================="

    echo "Enter your choice:"
    read -r choice || exit 0

    case $choice in

        1)
            display_buses
            ;;

        2)
            search_bus
            ;;

        3)
            check_availability
            ;;

        4)
            book_ticket
            ;;

        5)
            view_ticket
            ;;

        6)
            cancel_ticket
            ;;

        7)
            admin_menu
            ;;

        8)
            echo "Thank you for using our reservation system"
            exit 0
            ;;

        *)
            echo "Invalid choice"
            ;;
    esac
done

